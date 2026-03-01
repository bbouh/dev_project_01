# VProfile - Multi-VM Enterprise Infrastructure

<p align="center">
  <img src="https://img.shields.io/badge/Vagrant-2.4+-1868F2?style=for-the-badge&logo=vagrant&logoColor=white" alt="Vagrant">
  <img src="https://img.shields.io/badge/VirtualBox-7.0+-183A6E?style=for-the-badge&logo=virtualbox&logoColor=white" alt="VirtualBox">
  <img src="https://img.shields.io/badge/Tomcat-9.0-F8A735?style=for-the-badge&logo=apache-tomcat&logoColor=white" alt="Tomcat">
  <img src="9.0-F8A735?logo=mariadb&logoColor=white" alt="MariaDB">
  <img src="https://img.shields.io/badge/RabbitMQ-3.9-FF6600?style=for-the-badge&logo=rabbitmq&logoColor=white" alt="RabbitMQ">
  <img src="https://img.shields.io/badge/Nginx-1.18-009639?style=for-the-badge&logo=nginx&logoColor=white" alt="Nginx">
</p>

> A production-ready multi-machine Vagrant infrastructure for deploying a complete Java web application stack with MySQL, Memcached, RabbitMQ, Tomcat, and Nginx reverse proxy.

---

## 📑 Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Infrastructure Details](#infrastructure-details)
- [Project Structure](#project-structure)
- [Configuration](#configuration)
- [Deployment Flow](#deployment-flow)
- [Troubleshooting](#troubleshooting)
- [Customization](#customization)
- [Technical Notes](#technical-notes)
- [Future Improvements](#future-improvements)
- [License](#license)

---

## 🎯 Overview

**VProfile** is an enterprise-grade multi-VM infrastructure project designed to demonstrate a complete Java web application deployment stack. This project showcases advanced DevOps skills including infrastructure-as-code, multi-machine provisioning, service orchestration, and security hardening.

### Key Features

- ✅ **5 Virtual Machines** running simultaneously
- ✅ **High Availability** design with separate services
- ✅ **Automated Provisioning** using shell scripts
- ✅ **Security Hardened** with firewall and SELinux configuration
- ✅ **Idempotent** deployment scripts (re-run safe)
- ✅ **Production-Ready** error handling and logging

---

## 🏗️ Architecture

### Network Topology

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                                    HOST MACHINE                              │
│                                                                             │
│   ┌─────────────────────────────────────────────────────────────────┐     │
│   │                    VirtualBox Network (Host-Only)                │     │
│   │                         10.10.50.0/24                            │     │
│   └─────────────────────────────────────────────────────────────────┘     │
│                                      │                                      │
│                                      │ Port Forwarding                      │
│                                      │ localhost:8080 → web01:80            │
│                                      ▼                                      │
│   ┌────────────────────────────────────────────────────────────────────┐  │
│   │                         web01 (Nginx)                              │  │
│   │                    Ubuntu 22.04 LTS                               │  │
│   │              10.10.50.11  │  Reverse Proxy                        │  │
│   └─────────────────────────────────┬──────────────────────────────────┘  │
│                                     │                                       │
│   ─────────────────────────────────┼────────────────────────────────────   │
│                                     │                                       │
│   ┌────────────────────────────────┼──────────────────────────────────┐   │
│   │                        app01 (Tomcat)                            │   │
│   │                    CentOS Stream 9                               │   │
│   │              10.10.50.12  │  Java Web Application               │   │
│   │                         Port: 8080                                │   │
│   └─────────────────────────────────┬──────────────────────────────────┘   │
│                                     │                                       │
│   ────────────────────────────────┼──────────────────────────────────────  │
│                 ┌─────────────────┼─────────────────┐                      │
│                 │                 │                 │                      │
│   ┌────────────┴────────┐  ┌────┴────────┐  ┌────┴────────────┐       │
│   │      db01            │  │    mc01     │  │     rmq01       │       │
│   │    (MariaDB)        │  │ (Memcached) │  │   (RabbitMQ)    │       │
│   │  CentOS Stream 9    │  │      │       │  │      │          │       │
│   │  10.10.50.15        │  │  10.10.50.14 │  │  10.10.50.16   │       │
│   │     Port: 3306      │  │    Port:11211│  │    Port: 5672   │       │
│   └─────────────────────┘  └─────────────┘  └──────────────────┘       │
│                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### Service Flow

```
┌──────────┐     ┌───────────┐     ┌───────────┐     ┌───────────┐
│  Client  │────▶│  Nginx    │────▶│  Tomcat   │────▶│ MariaDB   │
│ Browser  │     │ (Proxy)   │     │  (App)    │     │  (DB)     │
└──────────┘     └───────────┘     └───────────┘     └───────────┘
                                              │              │
                                              │              │
                                         ┌────┴─────┐  ┌───┴────┐
                                         │ Memcached │  │RabbitMQ│
                                         │ (Cache)   │  │ (MQ)   │
                                         └───────────┘  └────────┘
```

---

## 📋 Prerequisites

### System Requirements

| Requirement | Minimum | Recommended |
|-------------|---------|-------------|
| **CPU Cores** | 4 cores | 8+ cores |
| **RAM** | 8 GB | 16 GB |
| **Disk Space** | 20 GB free | 50 GB free |
| **Operating System** | macOS, Linux, Windows 10/11 | macOS, Linux |

### Software Requirements

```bash
# Required Software
- Vagrant      >= 2.4.0
- VirtualBox   >= 7.0
- Git          >= 2.0
```

### Vagrant Plugins

```bash
# Install required Vagrant plugins
vagrant plugin install vagrant-hostmanager
```

---

## 🚀 Quick Start

### 1. Clone the Repository

```bash
git clone https://github.com/bbouh/dev_project_01.git
cd dev_project_01
```

### 2. Start All VMs

```bash
vagrant up
```

### 3. Verify Deployment

```bash
# Check all VMs are running
vagrant status

# Access the application
# Open your browser: http://localhost:8080
```

### 4. Login Credentials

| Field | Value |
|-------|-------|
| Username | `admin` |
| Password | `admin123` |

---

## 🖥️ Infrastructure Details

### Virtual Machines

| VM Name | Role | OS | IP Address | CPU | Memory | Services |
|---------|------|-----|------------|-----|--------|----------|
| **web01** | Reverse Proxy | Ubuntu 22.04 LTS | 10.10.50.11 | 1 | 1600 MB | Nginx 1.18 |
| **app01** | Application Server | CentOS Stream 9 | 10.10.50.12 | 1 | 1600 MB | Tomcat 9, Java 17 |
| **db01** | Database | CentOS Stream 9 | 10.10.50.15 | 1 | 1024 MB | MariaDB 10.5 |
| **mc01** | Cache | CentOS Stream 9 | 10.10.50.14 | 1 | 1024 MB | Memcached 1.6 |
| **rmq01** | Message Broker | CentOS Stream 9 | 10.10.50.16 | 1 | 1024 MB | RabbitMQ 3.9 |

### Services Configuration

#### Database (db01)
```
Service:     MariaDB 10.5
Port:        3306
Database:    accounts
User:        admin
Password:    admin123
Bind Address: 0.0.0.0 (accessible from all VMs)
```

#### Cache (mc01)
```
Service:     Memcached 1.6
Port:        11211 (TCP)
Protocol:    Text/Binary
Max Conn:    1024
Cache Size:  64 MB
```

#### Message Broker (rmq01)
```
Service:     RabbitMQ 3.9
Port:        5672 (AMQP)
Management:  15672 (disabled by default)
User:        test
Password:    test
VHost:       /
```

#### Application Server (app01)
```
Service:     Apache Tomcat 9.0
Port:        8080 (HTTP)
Java:        OpenJDK 17
Build Tool:  Maven 3.9.9
Application: VProfile (Spring Boot)
```

#### Web Server (web01)
```
Service:     Nginx 1.18
Port:        80 (HTTP)
Config:      Reverse Proxy to app01:8080
Keepalive:  32 connections
```

---

## 📁 Project Structure

```
dev_project_01/
├── Vagrantfile              # Multi-VM configuration
├── application.properties   # Application configuration
│
├── provisioning-scripts/    # Infrastructure automation
│   ├── mysql.sh           # MariaDB provisioning
│   ├── memcache.sh       # Memcached provisioning
│   ├── rabbitmq.sh       # RabbitMQ provisioning
│   ├── tomcat.sh         # Tomcat & app deployment
│   ├── nginx.sh          # Nginx reverse proxy
│   └── backend.sh        # All-in-one backend (alternative)
│
├── docs/                  # Documentation
│   └── README.md
│
└── .vagrant/              # Vagrant metadata (auto-generated)
```

---

## ⚙️ Configuration

### Application Properties

The application is configured via `application.properties`:

```properties
# Database Configuration
jdbc.driverClassName=com.mysql.cj.jdbc.Driver
jdbc.url=jdbc:mysql://db01:3306/accounts
jdbc.username=admin
jdbc.password=admin123

# Memcached Configuration
memcached.active.host=mc01
memcached.active.port=11211
memcached.standBy.host=mc01
memcached.standBy.port=11211

# RabbitMQ Configuration
rabbitmq.address=rmq01
rabbitmq.port=5672
rabbitmq.username=test
rabbitmq.password=test
```

### Network Configuration

- **Host-Only Network**: 10.10.50.0/24
- **Port Forwarding**: localhost:8080 → web01:80
- **DNS Resolution**: Handled by vagrant-hostmanager plugin

---

## 📦 Deployment Flow

### Boot Sequence

```
1. Vagrantfile Parsed
   │
   ├─▶ db01 (MariaDB) - First
   │     └─▶ mysql.sh executes
   │         - Install MariaDB
   │         - Create database & user
   │         - Import schema
   │
   ├─▶ mc01 (Memcached) - Parallel
   │     └─▶ memcache.sh executes
   │         - Install Memcached
   │         - Configure network binding
   │         - Setup firewall rules
   │
   ├─▶ rmq01 (RabbitMQ) - Parallel
   │     └─▶ rabbitmq.sh executes
   │         - Install Erlang + RabbitMQ
   │         - Create user & permissions
   │         - Configure firewall
   │
   ├─▶ app01 (Tomcat) - After dependencies
   │     └─▶ tomcat.sh executes
   │         - Install Java & Maven
   │         - Clone application repository
   │         - Build WAR file
   │         - Deploy to Tomcat
   │
   └─▶ web01 (Nginx) - Last
         └─▶ nginx.sh executes
             - Install Nginx
             - Configure reverse proxy
             - Start service
```

### Provisioning Scripts

| Script | VM | Purpose |
|--------|-----|---------|
| `mysql.sh` | db01 | MariaDB installation, database creation, user management |
| `mem mc01 | Memcache.sh` |cached installation, network configuration |
| `rabbitmq.sh` | rmq01 | RabbitMQ installation, user creation |
| `tomcat.sh` | app01 | Java, Maven, Tomcat, application build & deployment |
| `nginx.sh` | web01 | Nginx installation, reverse proxy setup |
| `backend.sh` | * | All-in-one alternative for single VM testing |

---

## 🔧 Troubleshooting

### Common Issues

#### 1. VMs Not Starting

```bash
# Check VirtualBox is running
vagrant status

# Destroy and rebuild
vagrant destroy -f
vagrant up
```

#### 2. Service Connection Issues

```bash
# Check service status on each VM
vagrant ssh db01 -c "sudo systemctl status mariadb"
vagrant ssh mc01 -c "sudo systemctl status memcached"
vagrant ssh rmq01 -c "sudo systemctl status rabbitmq-server"
vagrant ssh app01 -c "sudo systemctl status tomcat"
vagrant ssh web01 -c "sudo systemctl status nginx"
```

#### 3. Application Errors

```bash
# View Tomcat logs
vagrant ssh app01 -c "sudo journalctl -u tomcat -f"

# View application logs
vagrant ssh app01 -c "sudo tail -f /var/log/tomcat/catalina.out"
```

#### 4. Network Connectivity

```bash
# Test connectivity between VMs
vagrant ssh app01 -c "ping -c 3 db01"
vagrant ssh app01 -c "nc -zv mc01 11211"
vagrant ssh app01 -c "nc -zv rmq01 5672"
```

#### 5. Rebuild Specific VM

```bash
# Destroy and rebuild specific VM
vagrant destroy -f app01
vagrant up app01
```

---

## 🎨 Customization

### Enable Public Network Access

To access the application from your local network:

```bash
# Replace 'wlp2s0' with your network interface name
ENABLE_PUBLIC_NET=1 VAGRANT_PUBLIC_BRIDGE=wlp2s0 vagrant up
```

### Increase Memory for Maven Builds

```ruby
# Edit Vagrantfile and increase app01 memory
app01.vm.provider "virtualbox" do |vb|
  vb.memory = 2048  # 2GB for Maven builds
end
```

### Use Different Database

```bash
# Edit application.properties
jdbc.url=jdbc:mysql://your-db-host:3306/your-database
```

---

## 📝 Technical Notes

### SELinux Configuration

The provisioning scripts handle SELinux automatically:
- Memcached: SELinux boolean `memcached_bind` enabled
- Tomcat: SELinux booleans for network connectivity

### Firewall Configuration

All necessary ports are opened automatically:
- db01: 3306 (MySQL)
- mc01: 11211 (Memcached)
- rmq01: 5672 (RabbitMQ)
- app01: 8080 (Tomcat)
- web01: 80 (Nginx)

### Idempotency

All provisioning scripts are idempotent:
- They use marker files in `/var/lib/vagrant-provision/`
- Re-running scripts is safe and won't duplicate resources

---

## 🚧 Future Improvements

- [ ] Add Elasticsearch for full-text search
- [ ] Implement Docker containers for microservices
- [ ] Add Kubernetes cluster deployment
- [ ] Implement CI/CD pipeline with Jenkins
- [ ] Add Prometheus and Grafana monitoring
- [ ] Implement SSL/TLS with Let's Encrypt
- [ ] Add backup automation for database

---

## 📄 License

This project is licensed under the MIT License.

---

## 👏 Acknowledgments

- [vprofile-project](https://github.com/hkhcoder/vprofile-project) - Java application source
- [Apache Tomcat](https://tomcat.apache.org/) - Application server
- [MariaDB](https://mariadb.org/) - Database
- [RabbitMQ](https://www.rabbitmq.com/) - Message broker
- [Nginx](https://nginx.org/) - Web server
- [Vagrant](https://www.vagrantup.com/) - Infrastructure automation

---

## 📊 Project Status

<p align="center">
  <img src="https://img.shields.io/badge/Status-Production_Ready-brightgreen?style=for-the-badge">
  <img src="https://img.shields.io/badge/Last_Updated-Feb_2026-orange?style=for-the-badge">
</p>

---

<div align="center">
  
**Built with ❤️ using Vagrant, VirtualBox, and Shell Scripts**

*Star ⭐ this repo if you found it useful!*

</div>
