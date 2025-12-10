#!/usr/bin/env python3
"""
Remote Admin Toolkit - Central Server API
Provides REST API for computer registration and management
Author: System Administrator
Version: 1.0
"""

from flask import Flask, request, jsonify, render_template_string
from flask_sqlalchemy import SQLAlchemy
from datetime import datetime
import os
import json


app = Flask(__name__)
# Configure database
db_path = os.path.join(os.path.dirname(__file__), 'registry.db')
app.config['SQLALCHEMY_DATABASE_URI'] = f'sqlite:///{db_path}'
app.config['SQLALCHEMY_TRACK_MODIFICATIONS'] = False

db = SQLAlchemy(app)


# Database Models
class Computer(db.Model):
    id = db.Column(db.Integer, primary_key=True)
    hostname = db.Column(db.String(255), unique=True, nullable=False)
    anydesk_id = db.Column(db.String(20))
    mac_address = db.Column(db.String(17))
    ip_addresses = db.Column(db.Text)
    os_name = db.Column(db.String(100))
    os_version = db.Column(db.String(100))
    os_build = db.Column(db.String(100))
    processor = db.Column(db.String(255))
    memory_gb = db.Column(db.Float)
    disk_size_gb = db.Column(db.Float)
    manufacturer = db.Column(db.String(255))
    model = db.Column(db.String(255))
    registration_date = db.Column(db.String(20))
    last_checkin = db.Column(db.String(20))
    status = db.Column(db.String(20), default='active')
    unique_identifier = db.Column(db.String(255), unique=True)

    def to_dict(self):
        return {
            'id': self.id,
            'hostname': self.hostname,
            'anydesk_id': self.anydesk_id,
            'mac_address': self.mac_address,
            'ip_addresses': self.ip_addresses,
            'os_name': self.os_name,
            'os_version': self.os_version,
            'os_build': self.os_build,
            'processor': self.processor,
            'memory_gb': self.memory_gb,
            'disk_size_gb': self.disk_size_gb,
            'manufacturer': self.manufacturer,
            'model': self.model,
            'registration_date': self.registration_date,
            'last_checkin': self.last_checkin,
            'status': self.status,
            'unique_identifier': self.unique_identifier
        }


class ConnectionHistory(db.Model):
    id = db.Column(db.Integer, primary_key=True)
    computer_id = db.Column(db.Integer, db.ForeignKey('computer.id'))
    connected_at = db.Column(db.String(20))
    disconnected_at = db.Column(db.String(20))
    remote_ip = db.Column(db.String(45))

    computer = db.relationship('Computer', backref=db.backref('connections', lazy=True))


@app.route('/api/register', methods=['POST'])
def register_computer():
    """Register a new computer or update existing registration"""
    try:
        data = request.get_json()
        
        # Validate required fields
        required_fields = ['hostname', 'unique_identifier']
        for field in required_fields:
            if field not in data:
                return jsonify({'error': f'Missing required field: {field}'}), 400
        
        # Check if computer already exists
        computer = Computer.query.filter_by(unique_identifier=data['unique_identifier']).first()
        
        if computer:
            # Update existing computer
            for key, value in data.items():
                if hasattr(computer, key):
                    setattr(computer, key, value)
            computer.last_checkin = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
        else:
            # Create new computer
            if 'registration_date' not in data:
                data['registration_date'] = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
            data['last_checkin'] = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
            
            computer = Computer(**data)
            db.session.add(computer)
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Computer registered successfully',
            'computer_id': computer.id
        }), 201
        
    except Exception as e:
        db.session.rollback()
        return jsonify({'error': str(e)}), 500


@app.route('/api/computers', methods=['GET'])
def get_computers():
    """Get list of all registered computers"""
    try:
        computers = Computer.query.all()
        return jsonify({
            'computers': [comp.to_dict() for comp in computers]
        })
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/api/computer/<int:computer_id>', methods=['GET'])
def get_computer(computer_id):
    """Get details of a specific computer"""
    try:
        computer = Computer.query.get_or_404(computer_id)
        return jsonify({'computer': computer.to_dict()})
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/api/computer/<anydesk_id>', methods=['GET'])
def get_computer_by_anydesk(anydesk_id):
    """Get computer by AnyDesk ID"""
    try:
        computer = Computer.query.filter_by(anydesk_id=anydesk_id).first_or_404()
        return jsonify({'computer': computer.to_dict()})
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@app.route('/api/computer/<int:computer_id>', methods=['PUT'])
def update_computer(computer_id):
    """Update computer information"""
    try:
        computer = Computer.query.get_or_404(computer_id)
        data = request.get_json()
        
        for key, value in data.items():
            if hasattr(computer, key):
                setattr(computer, key, value)
        
        computer.last_checkin = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Computer updated successfully'
        })
    except Exception as e:
        db.session.rollback()
        return jsonify({'error': str(e)}), 500


@app.route('/api/computer/<int:computer_id>', methods=['DELETE'])
def delete_computer(computer_id):
    """Delete a computer from the registry"""
    try:
        computer = Computer.query.get_or_404(computer_id)
        db.session.delete(computer)
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': 'Computer deleted successfully'
        })
    except Exception as e:
        db.session.rollback()
        return jsonify({'error': str(e)}), 500


@app.route('/api/status/<int:computer_id>', methods=['POST'])
def update_status(computer_id):
    """Update the status of a computer"""
    try:
        computer = Computer.query.get_or_404(computer_id)
        data = request.get_json()
        
        status = data.get('status', 'active')
        computer.status = status
        computer.last_checkin = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
        
        db.session.commit()
        
        return jsonify({
            'success': True,
            'message': f'Status updated to {status}'
        })
    except Exception as e:
        db.session.rollback()
        return jsonify({'error': str(e)}), 500


@app.route('/')
def dashboard():
    """Web dashboard for viewing registered computers"""
    try:
        computers = Computer.query.all()
        
        html_template = '''
<!DOCTYPE html>
<html>
<head>
    <title>Remote Admin Toolkit - Dashboard</title>
    <style>
        body { font-family: Arial, sans-serif; margin: 20px; }
        table { border-collapse: collapse; width: 100%; }
        th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
        th { background-color: #f2f2f2; }
        .status-active { color: green; }
        .status-inactive { color: red; }
        .status-unknown { color: orange; }
    </style>
</head>
<body>
    <h1>Remote Admin Toolkit - Computer Registry</h1>
    <p>Total computers: {{ computers|length }}</p>
    <table>
        <tr>
            <th>ID</th>
            <th>Hostname</th>
            <th>AnyDesk ID</th>
            <th>IP Addresses</th>
            <th>OS</th>
            <th>Memory (GB)</th>
            <th>Status</th>
            <th>Last Check-in</th>
        </tr>
        {% for comp in computers %}
        <tr>
            <td>{{ comp.id }}</td>
            <td>{{ comp.hostname }}</td>
            <td>{{ comp.anydesk_id or 'N/A' }}</td>
            <td>{{ comp.ip_addresses or 'N/A' }}</td>
            <td>{{ comp.os_name }} {{ comp.os_version }}</td>
            <td>{{ comp.memory_gb or 'N/A' }}</td>
            <td class="status-{{ comp.status }}">{{ comp.status.title() }}</td>
            <td>{{ comp.last_checkin or 'Never' }}</td>
        </tr>
        {% endfor %}
    </table>
</body>
</html>
        '''
        
        return render_template_string(html_template, computers=computers)
        
    except Exception as e:
        return f"<h1>Error loading dashboard: {str(e)}</h1>"


def init_db():
    """Initialize the database"""
    with app.app_context():
        db.create_all()
        print("Database initialized successfully!")


if __name__ == '__main__':
    # Initialize database
    init_db()
    
    # Run the server
    app.run(host='0.0.0.0', port=5000, debug=True)