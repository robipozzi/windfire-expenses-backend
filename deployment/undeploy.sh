#!/bin/bash
cd "$(dirname "$0")" || exit 1
source ../common.sh

# ***** Undeploy script for Windfire Expenses Backend component *****

# ===== DEFAULT VALUES =====
ASSUME_YES=false
PURGE_DATA=false

# ===== MAIN FUNCTION =====
main() {
    # Display header
    echo -e "${BOLD}${BLU}############################################################################${RESET}"
    echo -e "${BOLD}${BLU}############### Windfire Expenses Backend undeploy procedure #############${RESET}"
    echo -e "${BOLD}${BLU}############################################################################${RESET}"
    echo

    # Parse arguments
    parseArgs "$@"

    # Start undeployment
    undeploy
}

parseArgs()
{
    echo -e "${BOLD}Parsing arguments...${RESET}"
    PLATFORM_OPTION=
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                printHelp
                exit 0
                ;;
            -y|--yes)
                ASSUME_YES=true
                shift
                ;;
            --purge-data)
                PURGE_DATA=true
                shift
                ;;
            -*)
                echo -e "${RED}Error: Unknown option '$1'${RESET}"
                echo "Use --help for usage information"
                exit 1
                ;;
            *)
                PLATFORM_OPTION=$1
                shift
                ;;
        esac
    done
    selectDeploymentPlatform
    echo -e "${BOLD}Selected platform: ${DEPLOY_PLATFORM}${RESET}"
}

undeploy()
{
    setFunction
    $DEPLOY_FUNCTION
}

setFunction()
{
    while true; do
        case $DEPLOY_PLATFORM in
            raspberry) DEPLOY_FUNCTION="undeployFromRaspberry"
                return
                ;;
            *)  echo -e "${RED}No valid option selected${RESET}"
                PLATFORM_OPTION=""
                PLATFORM_SELECTED=false
                selectDeploymentPlatform || exit 1
                ;;
        esac
    done
}

confirmUndeploy()
{
    if [ "$ASSUME_YES" == true ]; then
        return
    fi
    local answer dataNote="app/data is kept (owned by root)"
    if [ "$PURGE_DATA" == true ]; then
        dataNote="app/data is DELETED too"
    fi
    read -r -p "${YELLOW}This stops and removes the windfire-expenses-backend service, its encrypted secret, application folder and system user; ${dataNote}. Continue? [y/N]: ${END}" answer
    case $answer in
        y|Y|yes|YES) ;;
        *)  echo -e "${CYAN}Undeploy cancelled${RESET}"
            exit 0
            ;;
    esac
}

undeployFromRaspberry()
{
    ## Undeploy Windfire Expenses Backend component from remote Raspberry box
    echo -e "${BLU}Undeploy Windfire Expenses Backend component from Raspberry Pi ...${RESET}"
    confirmUndeploy
    export ANSIBLE_CONFIG=$PWD/raspberry/ansible.cfg
    echo -e "${YELLOW}Ansible will ask for the BECOME password: the sudo password of user pi on the Raspberry${RESET}"
    if runWithAnsibleSshKey ansible-playbook raspberry/windfire-expenses-backend-undeploy.yaml -e "purge_data=$PURGE_DATA"; then
        echo -e "${GREEN}Windfire Expenses Backend removed from Raspberry Pi${RESET}"
        echo
    else
        echo -e "${RED}Undeployment failed: see Ansible output above${RESET}"
        exit 1
    fi
}

# ===== HELP FUNCTION =====
printHelp() {
    echo -e "${BOLD}╔═════════════════════════════════════════════════════════╗${RESET}"
    echo -e "${BOLD}║    Windfire Expenses Backend - Undeploy Script          ║${RESET}"
    echo -e "${BOLD}╚═════════════════════════════════════════════════════════╝${RESET}"
    echo
    echo -e "${BOLD}DESCRIPTION:${RESET}"
    echo -e "Stops and removes the windfire-expenses-backend systemd service, its encrypted secret, the application"
    echo -e "folder and the windfire-expenses system user and group from the expenses_service Ansible host group."
    echo -e "app/data is kept, owned by root, for a later deploy, unless --purge-data is given."
    echo
    echo -e "${BOLD}USAGE:${RESET}"
    echo -e "    ./undeploy.sh [1] [-y] [--purge-data]"
    echo
    echo -e "${BOLD}ARGUMENTS:${RESET}"
    echo -e "1                       Deployment platform: 1=Raspberry (prompted if omitted)"
    echo
    echo -e "${BOLD}OPTIONS:${RESET}"
    echo -e "-y, --yes               Do not ask for confirmation (the sudo password of user pi is still asked)"
    echo -e "--purge-data            Delete app/data too"
    echo -e "-h, --help              Display this help message and exit"
    echo
    echo -e "${BOLD}EXIT CODES:${RESET}"
    echo -e "   0   Success, or cancelled by the operator"
    echo -e "   1   Invalid arguments or failed undeployment"
}

# ===== EXECUTION =====
main "$@"
