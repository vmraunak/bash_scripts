#!/usr/bin/env bash
# -------------------------------------------------------------
# Variables
# -------------------------------------------------------------
OS_TYPE=$(uname)                                                 # checks for OS Type 
OS=$(grep -oP '(?<=^NAME=")[^ "]+' /etc/os-release)              # Linux Distro name
OS_VERSION=$(grep -oP '(?<=^VERSION=")\d+' /etc/os-release)      # checks for Linux Distro Version
BIN_PATH="/usr/bin"
SCRIPT_HOME=$(pwd) 

# Main Function 
function main {
    os_support &&
    install_python &&
    install_ansible &&
    ssh_key_add &&
    ansible_inventory_setup
}

# checks For OS Support 
function os_support {
    if [[ "$OS_TYPE" -ne "Linux" ]]; then #checks for Linux OS
        echo "The Platform is not Linux"
        exit 1
    fi

    echo "The operating System is Linux"
    #This script will check for Rocky Linux 8, CentOS 7, Amazon Linux 2 , Amazon Linux 2023 , Ubuntu 22 and Ubuntu 20
    if  [[ "$OS" == "Rocky" && "$OS_VERSION" == "8" ]] || \
        [[ "$OS" == "CentOS" && "$OS_VERSION" == "7" ]] || \
        [[ "$OS" == "Amazon" && ( "$OS_VERSION" == "2023" ||  "$OS_VERSION" == "2" ) ]] || \
        [[ "$OS" == "Ubuntu" && ( "$OS_VERSION" == "22"  || "$OS_VERSION" == "20" ) ]] ; then 
        echo "This is "$OS" "$OS_VERSION""
    else 
        echo "Unsupported Linux Distro"
        exit 1
    fi
}

function install_python {         
    if [[ ! -x "$BIN_PATH"/python3 ]] ; then 
        echo "Installing Python 3..."
        if [[ "$OS" == "Rocky" || "$OS" == "CentOS" || "$OS" == "Amazon" ]] ; then 
            # Only Python 3.6.8 can be installed on Rocky 8 and CentOS 7 through yum
            "$BIN_PATH"/yum install python3 -y 
        elif [[ "$OS" == "Ubuntu" ]] ; then 
            "$BIN_PATH"/apt install python3 -y
        fi
    fi
    PYTHON_VER="$("$BIN_PATH"/python3 --version 2>&1)"
    exit_status_msg "$?" "${PYTHON_VER} installed!" "Error while installing Python"
}

function install_ansible {
    if [[ ! -x "$BIN_PATH"/ansible ]] ; then    
    echo "Installing Ansible..."
        if [[ "$OS" == "Rocky" || "$OS" == "CentOS" ]] ; then
            "$BIN_PATH"/yum install epel-release -y 
            "$BIN_PATH"/yum install ansible -y
        elif [[ "$OS" == "Amazon" && "$OS_VERSION" == "2" ]] ; then
            "$BIN_PATH"/amazon-linux-extras install epel -y 
            "$BIN_PATH"/yum install ansible -y
        elif [[ "$OS" == "Ubuntu" ]] ; then
            "$BIN_PATH"/apt install software-properties-common
            "$BIN_PATH"/apt-add-repository --yes --update ppa:ansible/ansible
            "$BIN_PATH"/apt install ansible -y
        elif [[ "$OS" == "Amazon" && "$OS_VERSION" == "2023" ]] ; then 
        # cURL comes pre installed with Amazon Linux 2023
            "$BIN_PATH"/curl https://bootstrap.pypa.io/get-pip.py -o "$SCRIPT_HOME"/get-pip.py
            "$BIN_PATH"/python3 "$SCRIPT_HOME"/get-pip.py 
            "$BIN_PATH"/rm -rf "$SCRIPT_HOME"/get-pip.py
            PIP_VER="$("$BIN_PATH"/python3 -m pip -V 2>&1)"
            exit_status_msg "$?" "$(echo "$PIP_VER" | awk '{print$1,$2}') installed!" "Error while installing Pip"
            "$BIN_PATH"/python3 -m pip install ansible
            "$BIN_PATH"/ln -s /usr/local/bin/ansible $"$BIN_PATH"/ansible
            "$BIN_PATH"/mkdir /etc/ansible && "$BIN_PATH"/touch /etc/ansible/hosts /etc/ansible/ansible.cfg
        fi
    fi
    ANSIBLE_VER="$("$BIN_PATH"/ansible --version 2>&1)"
    exit_status_msg "$?" "$(echo "$ANSIBLE_VER" | head -n1) installed!" "Error while installing Ansible"
}

function ssh_key_add {
    # Assuming that OpenSSH comes pre installed for cloud servers but here still checking for own sanity
    if [[ ! -x /bin/ssh && ! -d /etc/ssh ]] ; then 
        echo "OpenSSH is not pre installed"
        exit 1
    fi
    if [[ ! -f /root/.ssh/id_rsa.pub ]] ; then # If Public key not found then creating new key 
        "$BIN_PATH"/ssh-keygen -t rsa -N "" -f /root/.ssh/id_rsa 
    fi
    "$BIN_PATH"/cat /root/.ssh/id_rsa.pub >> /root/.ssh/authorized_keys
    exit_status_msg "$?" "Key added succesfully!" "Could not add key"
}

function ansible_inventory_setup {

host_regex="localhost ansible_connection=local" 
host_file="/etc/ansible/hosts" 
if  "$BIN_PATH"/grep -qP '\s*localhost\s*ansible_connection=local\s*' "$host_file" ; then
    echo "localhost target and connection variable found in inventory file"
    return
else 
    echo "$host_regex" >> "$host_file"
fi
exit_status_msg "$?" "Inventory file configured succesfully!" "Could not configure inventory file"
}

# Status message for last executed command 
function exit_status_msg {
    if [[ "$1" == 0 ]] ; then 
        echo "$2"
    else
        echo "$3" >&2
        exit $1
    fi
}
main ; exit
