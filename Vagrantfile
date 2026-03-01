Vagrant.configure("2") do |config|
  # ---- Plugin guard ----
  unless Vagrant.has_plugin?("vagrant-hostmanager")
    raise "This project requires the vagrant-hostmanager plugin. Install it with: vagrant plugin install vagrant-hostmanager"
  end

  # ---- Hostname management (host <-> guest) ----
  config.hostmanager.enabled = true
  config.hostmanager.manage_host = true
  config.hostmanager.manage_guest = true
  config.hostmanager.ignore_private_ip = false
  config.hostmanager.include_offline = true

  # Reduce surprises
  # config.vm.synced_folder ".", "/vagrant", type: "virtualbox" // requirer to install :: vagrant plugin install vagrant-vbguest
  #SOLUTION 
  config.vm.synced_folder ".", "/vagrant",
    type: "rsync",
    rsync__auto: true,
    rsync__exclude: [".git/", ".vagrant/", "target/"],
    rsync__chown: true
  # -------------------------------
  # DB (MariaDB)
  # -------------------------------
  config.vm.define "db01" do |db01|
    db01.vm.box = "centos/stream9"
    db01.vm.hostname = "db01"
    db01.vm.network "private_network", ip: "10.10.50.15"

    db01.vm.provider "virtualbox" do |vb|
      vb.memory = 1024
    end

    db01.vm.provision "shell",
      path: "mysql.sh",
      privileged: true
  end

  # -------------------------------
  # Memcached
  # -------------------------------
  config.vm.define "mc01" do |mc01|
    mc01.vm.box = "centos/stream9"
    mc01.vm.hostname = "mc01"
    mc01.vm.network "private_network", ip: "10.10.50.14"

    mc01.vm.provider "virtualbox" do |vb|
      vb.memory = 1024
    end

    mc01.vm.provision "shell",
      path: "memcache.sh",
      privileged: true
  end

  # -------------------------------
  # RabbitMQ
  # -------------------------------
  config.vm.define "rmq01" do |rmq01|
    rmq01.vm.box = "centos/stream9"
    rmq01.vm.hostname = "rmq01"
    rmq01.vm.network "private_network", ip: "10.10.50.16"

    rmq01.vm.provider "virtualbox" do |vb|
      vb.memory = 1024
    end

    rmq01.vm.provision "shell",
      path: "rabbitmq.sh",
      privileged: true
  end

  # -------------------------------
  # App (Tomcat)
  # -------------------------------
  config.vm.define "app01" do |app01|
    app01.vm.box = "centos/stream9"
    app01.vm.hostname = "app01"
    app01.vm.network "private_network", ip: "10.10.50.12"

    app01.vm.provider "virtualbox" do |vb|
      vb.memory = 1600
    end

    app01.vm.provision "shell",
      path: "tomcat.sh",
      privileged: true
  end

  # -------------------------------
  # Web (Nginx) - the ONLY externally reachable VM
  # -------------------------------
  config.vm.define "web01" do |web01|
    web01.vm.box = "ubuntu/jammy64"
    web01.vm.hostname = "web01"

    # Internal network (VM-to-VM)
    web01.vm.network "private_network", ip: "10.10.50.11"

    # Host access (always works): http://localhost:8080
    web01.vm.network "forwarded_port", guest: 80, host: 8080, auto_correct: true

    # Optional LAN/Public access (requires a real NIC name on your host).
    # Enable with: ENABLE_PUBLIC_NET=1 VAGRANT_PUBLIC_BRIDGE=wlp2s0 vagrant up
    if ENV["ENABLE_PUBLIC_NET"] == "1"
      bridge_iface = ENV.fetch("VAGRANT_PUBLIC_BRIDGE", "wlp2s0")
      web01.vm.network "public_network", bridge: bridge_iface
    end

    web01.vm.provider "virtualbox" do |vb|
      vb.memory = 1600
    end

    web01.vm.provision "shell",
      path: "nginx.sh",
      privileged: true
  end
end