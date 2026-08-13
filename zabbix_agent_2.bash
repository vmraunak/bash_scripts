#!/usr/bin/env bash
CONFIG_FILE="/etc/zabbix/zabbix_agent2.conf"
read -p "Enter Central-Zabbix-Server-IP: " ZABBIX_IP
read -p "Enter hostname of the node-server: " HOST_NAME
main ()
{
        root_user_check # Checking the user first 
        zabbix_check
        agent_install
        zabbix_config_add
}

agent_install(){

        OS_check # Checking OS release file 

        case "${ID_LIKE:-$ID}" in 
                *rhel*|*centos*|*fedora*)
                        
                        case "$VERSION_ID" in 
                                10*)
                                        agent_install_alma_linux_10
                                        firewalld_rhel
                                ;;
                                9*)
                                        agent_install_rocky_linux_9
                                        firewalld_rhel
                                ;;
                                8*)
                                        agent_install_rocky_linux_8
                                        firewalld_rhel
                                ;;
                        esac
                ;;
                *debian*|*ubuntu*)
                        
                        case "$VERSION_ID" in
                                24.04*)
                                        agent_install_ubuntu_22_04
                                    ;;
                                22.04*)
                                        agent_install_ubuntu_22_04
                                    ;;
                                *) 
                                        echo "Unsure about this ubuntu distro"
                                    ;;
                        esac
                ;;
                *)
                        echo "I don't know which distro is this"
                ;; 
        esac

}

root_user_check () {

        if [[ $UID -ne 0 ]] ; then 
                echo "You are not root user, script exits"
                exit 1
        fi
}

OS_check () {

        if [[ -f /etc/os-release ]] ; then 
                . /etc/os-release

        else 
                echo "/etc/os-release missing :- can not determine OS"
                exit 1
        fi 
}

zabbix_check () {
        if [[ -f $CONFIG_FILE ]] ; then 
                echo "Zabbix Agent already installed"
                echo "script exits automatically"
                exit 2
        else
                echo "Zabbix Agent is not installed"
        fi
}

agent_install_alma_linux_10(){

        echo "Agent Installation for ${ID}"

}

agent_install_rocky_linux_9(){
        echo "Agent Installation for ${ID}"
        cd $HOME
        dnf localinstall -y https://repo.zabbix.com/zabbix/7.4/release/rocky/9/noarch/zabbix-release-latest-7.4.el9.noarch.rpm
        dnf install -y zabbix-agent2
}

agent_install_rocky_linux_8(){
        echo "Agent Installation for ${ID}"
        cd $HOME
        dnf localinstall -y https://repo.zabbix.com/zabbix/7.4/release/rocky/8/noarch/zabbix-release-latest-7.4.el8.noarch.rpm
        dnf install -y zabbix-agent2
}

firewalld_rhel () {
        firewall-cmd --zone=public --add-port=10050/tcp --permanent
        firewall-cmd --reload

}

agent_install_ubuntu_22_04(){
        echo "Test ${ID}"
        
}

agent_install_ubuntu_24_04(){
        echo "Test ${ID}"
        
}
zabbix_config_add() {

        # Validate input is not empty
        if [[ -z "$ZABBIX_IP" || -z "$HOST_NAME" ]]; then
                echo "Error: Both Server IP and Hostname are required." >&2
                exit 1
        fi

        # Apply changes to the config file in-place
        sed -i "s/^Server=.*/Server=${ZABBIX_IP}/" "$CONFIG_FILE"
        sed -i "s/^ServerActive=.*/ServerActive=${ZABBIX_IP}/" "$CONFIG_FILE"
        sed -i "s/^Hostname=.*/Hostname=${HOST_NAME}/" "$CONFIG_FILE"

        echo "Configuration updated successfully in $CONFIG_FILE."
}
main "$@"
