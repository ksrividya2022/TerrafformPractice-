terraform {
  required_providers {
    azurerm = {
        source = "hashicorp/azurerm"
        version = "=4.1.0"
    }
  }
}

provider "azurerm" {
  features {}

  subscription_id = "8fbd15a8-2d79-4fff-bcc9-dc28a041eea9"
}

resource "azurerm_resource_group" "rg" {
  name      = "BlinkitRG"
  location  = "East US2"
}

# Network Security Group
resource "azurerm_network_security_group" "nsg" {
  name                  = "blinkitnsg"
  location              = azurerm_resource_group.rg.location
  resource_group_name   = azurerm_resource_group.rg.name

  # Allow HTTP (Port 80)
  security_rule  {
    name                            = "Allow-HTTP"
    priority                        = 100
    direction                       = "Inbound"
    access                          = "Allow"
    protocol                        = "Tcp"
    source_port_range               = "*"
    destination_port_range          = "80"
    source_address_prefix           = "203.0.113.10"
    destination_address_prefix      = "*"    
  }

  # Allow SSH (Port 22)
  security_rule {
    name                       = "Allow-SSH"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "203.0.113.10"
    destination_address_prefix = "*"
  }

}

# Virtual Network
resource "azurerm_virtual_network" "vnet" {
  name                = "blinkit-vnet"
  address_space       = ["10.0.0.0/16"]
  location            = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
}

# Subnet
resource "azurerm_subnet" "subnet" {
  name                 = "blinkit-subnet"
  resource_group_name  = azurerm_resource_group.rg.name
  virtual_network_name = azurerm_virtual_network.vnet.name
  address_prefixes     = ["10.0.1.0/24"]
}

#  adding NSG to Subnet
resource "azurerm_subnet_network_security_group_association" "nsg-assoc" {
  subnet_id                     = azurerm_subnet.subnet.id
  network_security_group_id     = azurerm_network_security_group.nsg.id
}

# Public IP
resource "azurerm_public_ip" "pip" {
  name = "blinkit-pip"
  location = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  allocation_method = "Static"
}

# Network Interface (NIC)
resource "azurerm_network_interface" "nic" {
  name = "blinkit-nic"
  location = azurerm_resource_group.rg.location
  resource_group_name = azurerm_resource_group.rg.name
  ip_configuration {
    name = "internal"
    subnet_id = azurerm_subnet.subnet.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id = azurerm_public_ip.pip.id
  }
}

# Virtual Machine (Linux)
resource "azurerm_linux_virtual_machine" "linvm" {
  name                          = "blinkit-vm"
  resource_group_name           = azurerm_resource_group.rg.name
  location                      = azurerm_resource_group.rg.location
  size                          = "Standard_B2s"
  admin_username                = "devopsuser"
  admin_password = "Password@12345"
  disable_password_authentication = false
  network_interface_ids = [
    azurerm_network_interface.nic.id
  ]
  os_disk {
    caching = "ReadWrite"
    storage_account_type = "Standard_LRS"
    name = "blinkit-osdisk"
  }
  source_image_reference {
    publisher = "Canonical"
    offer = "0001-com-ubuntu-server-jammy"
    sku = "22_04-lts"
    version = "latest"
  }
}

