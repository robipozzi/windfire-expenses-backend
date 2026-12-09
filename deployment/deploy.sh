#!/bin/bash
cd "$(dirname "$0")" || exit 1
source ../common.sh

# ***** Deploy script for Windfire Expenses Backend component *****

# ===== DEFAULT VALUES =====
DEFAULT_KEYCLOAK_SERVER=raspberry01
DEFAULT_KEYCLOAK_SERVER_PORT=8443

# ===== MAIN FUNCTION =====
main() {
    echo -e "${BOLD}${BLU}##########################################################################${RESET}"
    echo -e "${BOLD}${BLU}########### Windfire Expenses Backend Service deploy procedure ###########${RESET}"
    echo -e "${BOLD}${BLU}##########################################################################${RESET}"
    echo

    parseArgs "$@"
    deploy
}

parseArgs()
{
    echo -e "${BOLD}Parsing arguments...${RESET}"
    PLATFORM_OPTION=
    FULL_DEPLOY=false
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                printHelp
                exit 0
                ;;
            --full)
                FULL_DEPLOY=true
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

deploy()
{
    setFunction
    $DEPLOY_FUNCTION
}

setFunction()
{
    while true; do
        case $DEPLOY_PLATFORM in
            raspberry) DEPLOY_FUNCTION="deployToRaspberry"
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

deployToRaspberry()
{
    echo -e "${BLU}Deploy Windfire Expenses Backend component to Raspberry Pi ...${RESET}"
    echo
    checkPrerequisites
    checkSSLCertificates
    collectKeycloakConfig
    collectSecrets
    if [ "$FULL_DEPLOY" == true ]; then
        runPlaybook raspberry/windfire-expenses-backend-full-deploy.yaml
    else
        runPlaybook raspberry/windfire-expenses-backend-deploy.yaml
    fi
}

# ===== PRE-FLIGHT FUNCTIONS =====
printBanner()
{
    local title="***** $1 *****"
    local line
    line=$(printf '%*s' "${#title}" '' | tr ' ' '*')
    echo -e "${BLU}${line}${RESET}"
    echo -e "${BLU}${title}${RESET}"
    echo -e "${BLU}${line}${RESET}"
}

checkPrerequisites()
{
    printBanner "Check deployment prerequisites"
    if ! command -v ansible-playbook >/dev/null 2>&1; then
        echo -e "${RED}Error: ansible-playbook not found on PATH. Install Ansible first (e.g. brew install ansible)${RESET}"
        exit 1
    fi
    echo -e "${GREEN}ansible-playbook found: $(command -v ansible-playbook)${RESET}"
    if [ ! -f "$ANSIBLE_SSH_KEY" ]; then
        echo -e "${RED}Error: Ansible SSH key $ANSIBLE_SSH_KEY not found${RESET}"
        exit 1
    fi
    echo -e "${GREEN}Ansible SSH key found: $ANSIBLE_SSH_KEY${RESET}"
    echo
}

checkSSLCertificates()
{
    printBanner "Check SSL certificates for Raspberry"
    if [ ! -f "$WINDFIRE_DEFAULT_CERTS_PROD_DIR/$WINDFIRE_SERVER_CERTIFICATE" ] || [ ! -f "$WINDFIRE_DEFAULT_CERTS_PROD_DIR/$WINDFIRE_SERVER_KEY" ]; then
        echo -e "${YELLOW}SSL certificate/key not found for raspberry environment. Generating...${RESET}"
        echo -e "${YELLOW}When prompted, select option 3 (Production)${RESET}"
        echo
        (cd ../app/ssl && ./generateServerCert.sh)
        if [ ! -f "$WINDFIRE_DEFAULT_CERTS_PROD_DIR/$WINDFIRE_SERVER_CERTIFICATE" ] || [ ! -f "$WINDFIRE_DEFAULT_CERTS_PROD_DIR/$WINDFIRE_SERVER_KEY" ]; then
            echo -e "${RED}Error: SSL certificate/key still missing in $WINDFIRE_DEFAULT_CERTS_PROD_DIR (was Production selected?)${RESET}"
            exit 1
        fi
    fi
    echo -e "${GREEN}SSL certificate and key found in $WINDFIRE_DEFAULT_CERTS_PROD_DIR${RESET}"
    echo
}

# ===== CONFIGURATION AND SECRETS COLLECTION FUNCTIONS =====
inputWithDefault()
{
    local label=$1
    local default=$2
    local value=
    while [[ -z "$value" ]]; do
        read -r -p "${CYAN}Input $label [${default}]: ${END}" value
        value=${value:-$default}
        if [[ -z "$value" ]]; then
            echo -e "${RED}$label cannot be blank${RESET}" >&2
        fi
    done
    echo "$value"
}

# Where the service fetches Keycloak's JWKS from (always the LAN Keycloak). The token issuer (KEYCLOAK_ISSUER_URL)
# is not asked: the playbook derives it from the exposure mode recorded on the Pi (/etc/ansible/facts.d/windfire.fact)
collectKeycloakConfig()
{
    printBanner "Collect Keycloak configuration"
    KEYCLOAK_SERVER=$(inputWithDefault "Keycloak server host" "$DEFAULT_KEYCLOAK_SERVER")
    KEYCLOAK_SERVER_PORT=$(inputWithDefault "Keycloak server port" "$DEFAULT_KEYCLOAK_SERVER_PORT")
    export KEYCLOAK_SERVER KEYCLOAK_SERVER_PORT
    echo
}

# The Anthropic API key is only exported to ansible-playbook, which encrypts it on the Pi with systemd-creds
collectSecrets()
{
    printBanner "Collect secrets"
    ANTHROPIC_API_KEY=
    while [[ -z "$ANTHROPIC_API_KEY" ]]; do
        read -r -s -p "${CYAN}Input Anthropic API key (not echoed): ${END}" ANTHROPIC_API_KEY
        echo
        if [[ -z "$ANTHROPIC_API_KEY" ]]; then
            echo -e "${RED}Anthropic API key cannot be blank${RESET}"
        fi
    done
    export ANTHROPIC_API_KEY
    echo
}

# ===== ANSIBLE FUNCTIONS =====
runPlaybook()
{
    local playbook=$1
    printBanner "Run Ansible playbook $playbook"
    export ANSIBLE_CONFIG=$PWD/raspberry/ansible.cfg
    echo -e "${YELLOW}Ansible will ask for the BECOME password: the sudo password of user pi on the Raspberry${RESET}"
    if runWithAnsibleSshKey ansible-playbook "$playbook"; then
        echo -e "${GREEN}Windfire Expenses Backend deployed and running on Raspberry Pi${RESET}"
        echo
    else
        echo -e "${RED}Deployment failed: see Ansible output above${RESET}"
        exit 1
    fi
}

# ===== HELP FUNCTION =====
printHelp() {
    echo -e "${BOLD}╔═════════════════════════════════════════════════════════╗${RESET}"
    echo -e "${BOLD}║    Windfire Expenses Backend - Deploy Script            ║${RESET}"
    echo -e "${BOLD}╚═════════════════════════════════════════════════════════╝${RESET}"
    echo
    echo -e "${BOLD}DESCRIPTION:${RESET}"
    echo -e "Deploys Windfire Expenses Backend to the expenses_service Ansible host group (raspberry01)"
    echo -e "and runs it as the windfire-expenses-backend systemd service, under the windfire-expenses system user."
    echo
    echo -e "${BOLD}USAGE:${RESET}"
    echo -e "    ./deploy.sh [1] [--full]"
    echo
    echo -e "${BOLD}ARGUMENTS:${RESET}"
    echo -e "1                       Deployment platform: 1=Raspberry (prompted if omitted)"
    echo
    echo -e "${BOLD}OPTIONS:${RESET}"
    echo -e "--full                  Upgrade the OS packages first (windfire-expenses-backend-full-deploy.yaml)"
    echo -e "-h, --help              Display this help message and exit"
    echo
    echo -e "${BOLD}WHAT THIS SCRIPT DOES:${RESET}"
    echo -e "1. Check that ansible-playbook and the Ansible SSH key are available"
    echo -e "2. Check the production server certificate and key (generated if missing)"
    echo -e "3. Ask for the Keycloak host and port used for the JWKS (default raspberry01:8443)"
    echo -e "4. Ask for the Anthropic API key (encrypted on the Pi with systemd-creds, never written in plaintext)"
    echo -e "5. Run the Ansible playbook (asks for the sudo password of user pi on the Raspberry):"
    echo -e "   check the shared CAs in /etc/windfire/ca, read the exposure mode from /etc/ansible/facts.d/windfire.fact"
    echo -e "   (KEYCLOAK_ISSUER_URL: public -> https://auth.windfire.cc, lan -> https://<Keycloak host>:<port>),"
    echo -e "   deploy (app/data is kept), start the systemd service and health-check it on port 8446"
    echo
    echo -e "${BOLD}EXIT CODES:${RESET}"
    echo -e "   0   Success"
    echo -e "   1   Invalid arguments, failed pre-flight check or failed deployment"
}

# ===== EXECUTION =====
main "$@"
