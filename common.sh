##### TERMINAL COLORS - START
# ===== COLOR CODES =====
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED=$'\e[1;31m'
MAGENTA=$'\e[1;35m'
BLU=$'\e[1;34m'
CYAN=$'\e[1;36m'
RESET='\033[0m'
END=$'\e[0m'
BOLD='\033[1m'
# ===== EMOJI =====
coffee=$'\xE2\x98\x95'
coffee3="${coffee} ${coffee} ${coffee}"
##### TERMINAL COLORS - END

###### Variable section - START
# ===== DEPLOYMENT / UNDEPLOYMENT VARIABLES =====
PLATFORM_OPTION=$1
PLATFORM_SELECTED=false
DEPLOY_PLATFORM=
DEPLOY_FUNCTION=
# Repository root (resolved from this file, so it works whatever the caller's working directory is)
WINDFIRE_EXPENSES_HOME="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WINDFIRE_SERVER_CERTIFICATE=windfire-expenses-backend.crt
WINDFIRE_SERVER_KEY=windfire-expenses-backend.key
ANSIBLE_SSH_KEY=$HOME/.ssh/ansible_rsa

# ===== PYTHON VIRTUAL ENVIRONMENTS VARIABLES =====
PYTHON_VIRTUAL_ENV=windfire-expenses-backend
PYTHON_VIRTUAL_ENV_TEST=windfire-expenses-backend-test

# ===== APPLICATION CONFIGURATION VARIABLES =====
ENVIRONMENT=

# ===== ROOT CA VARIABLES =====
WINDFIRE_ROOT_CA_KEY="WindfireRootCA.key"
WINDFIRE_ROOT_CA_CERTIFICATE="WindfireRootCA.crt"
WINDFIRE_DEFAULT_KEYSTORE_DIR=$HOME/opt/windfire/ssl/keystore
WINDFIRE_DEFAULT_TRUSTSTORE_DIR=$HOME/opt/windfire/ssl/truststore
WINDFIRE_DEFAULT_CERTS_PROD_DIR=$HOME/opt/windfire/ssl/certs/raspberry
###### Variable section - END

###### Function section - START
# Function to select and set programs run environment
selectEnvironment()
{
    ENVIRONMENT_SELECTION=$1
    if [[ -n "${ENVIRONMENT_SELECTION}" ]]; then
        echo
    else
        echo -e "${BLU}Select environment : ${RESET}"
        echo -e "${BLU}1. Development${RESET}"
        echo -e "${BLU}2. Test${RESET}"
        echo -e "${BLU}3. Production${RESET}"
        read ENVIRONMENT_SELECTION
    fi
    setEnvironment
}

setEnvironment()
{
    case $ENVIRONMENT_SELECTION in
        1)  ENVIRONMENT=dev
            ;;
        2)  ENVIRONMENT=test
            ;;
        3)  ENVIRONMENT=prod
            ;;
        *)  echo -e "${RED}No valid option selected${RESET}"
            selectEnvironment
            ;;
    esac
}

# Function to read a single KEY=value from an env file (.env can't be sourced: values with spaces, inline comments)
getEnvFileValue()
{
    local file=$1
    local key=$2
    local value
    value=$(grep -E "^${key}=" "$file" 2>/dev/null | tail -n 1)
    value=${value#*=}
    value=${value%%#*}
    value=$(echo "$value" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')
    value=${value#[\"\']}
    value=${value%[\"\']}
    echo "$value"
}

# Functions to select and set deployment platform
selectDeploymentPlatform()
{
    if [[ $PLATFORM_OPTION == "" && $PLATFORM_SELECTED == false ]]; then
        echo -e "${BLU}No platform option provided - Select deployment platform :${RESET}"
        echo -e "${GREEN}1. Raspberry${RESET}"
        if ! read PLATFORM_OPTION; then
            echo -e "${RED}No input available to select deployment platform${RESET}"
            exit 1
        fi
        setDeploymentPlatform
    else
        echo -e "${CYAN}Platform option provided as argument: $PLATFORM_OPTION${RESET}"
        setDeploymentPlatform
    fi
}

setDeploymentPlatform()
{
    case $PLATFORM_OPTION in
        1)  DEPLOY_PLATFORM="raspberry"
            PLATFORM_SELECTED=true
            ;;
        *)  echo -e "${RED}No valid option selected${RESET}"
            PLATFORM_OPTION=""
            PLATFORM_SELECTED=false
            selectDeploymentPlatform
            ;;
    esac
}
# ===== ANSIBLE SSH KEY =====
# Run a command (normally ansible-playbook) with ANSIBLE_SSH_KEY loaded in a private ssh-agent,
# stopped when the command ends. Every script that runs Ansible goes through this function.
# On macOS, Apple's ssh-add saves the key passphrase in the login Keychain on the first run and
# reads it from there afterwards, so it is asked only once. Elsewhere it is asked on every run.
# Usage: runWithAnsibleSshKey ansible-playbook <playbook> [args...]
runWithAnsibleSshKey()
{
    (
        eval "$(ssh-agent -s)" >/dev/null || exit 1
        trap 'ssh-agent -k >/dev/null' EXIT
        if [[ "$(uname -s)" == "Darwin" && -x /usr/bin/ssh-add ]]; then
            /usr/bin/ssh-add --apple-use-keychain "$ANSIBLE_SSH_KEY" \
                || { echo "ssh-add --apple-use-keychain failed, retrying without the Keychain" >&2; ssh-add "$ANSIBLE_SSH_KEY"; }
        else
            ssh-add "$ANSIBLE_SSH_KEY"
        fi || { echo "Error: ssh-add $ANSIBLE_SSH_KEY failed" >&2; exit 1; }
        "$@"
    )
}
###### Function section - END
