#!/bin/bash
source ../common.sh

# ***** Start FastAPI server for Windfire Expenses Backend

# ===== DEFAULT VALUES =====
LOG_LEVEL=
RUN_ENVIRONMENT=

# ===== MAIN FUNCTION =====
main() {
    echo -e "${BLU}########################################################################${RESET}"
    echo -e "${BLU}############### Windfire Expenses Backend FastAPI server ###############${RESET}"
    echo -e "${BLU}########################################################################${RESET}"
    echo

    parseArguments "$@"
    selectEnvironment "$RUN_ENVIRONMENT"

    # createPythonVenv.sh re-sources ../common.sh, which resets ENVIRONMENT: save it and restore after
    local selectedEnvironment=$ENVIRONMENT
    source ./createPythonVenv.sh
    ENVIRONMENT=$selectedEnvironment

    run
}

# ===== SERVER RUN FUNCTION =====
run()
{
    if [ ! -f .env ]; then
        echo -e "${RED}Error: app/.env not found: copy .env_PLACEHOLDER to .env and set the values${RESET}"
        exit 1
    fi
    echo -e "${YELLOW}Running Windfire Expenses Backend in environment : $ENVIRONMENT${RESET}"
    echo -e "${YELLOW}Starting server with: LOG_LEVEL=${LOG_LEVEL} ENVIRONMENT=$ENVIRONMENT python3 expensesApiServer.py${RESET}"
    LOG_LEVEL=${LOG_LEVEL} \
    ENVIRONMENT=$ENVIRONMENT \
    python3 expensesApiServer.py
}

# ===== ARGUMENT PARSING FUNCTION =====
parseArguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            1|2|3)
                RUN_ENVIRONMENT="$1"
                shift
                ;;
            --LOG_LEVEL)
                if [[ -z "$2" ]]; then
                    echo -e "${RED}Error: --LOG_LEVEL requires a value${RESET}"
                    exit 1
                fi
                LOG_LEVEL="$2"
                shift 2
                ;;
            -h|--help)
                printHelp
                exit 0
                ;;
            *)
                echo -e "${RED}Error: Unknown option '$1'${RESET}"
                echo "Use --help for usage information"
                exit 1
                ;;
        esac
    done
}

# ===== HELP FUNCTION =====
printHelp() {
    echo -e "${BOLD}USAGE:${RESET}"
    echo -e "    ./start-expenses-backend.sh [1|2|3] [--LOG_LEVEL LEVEL]"
    echo
    echo -e "1|2|3                   Application environment: 1=Development, 2=Test, 3=Production (prompted if omitted)"
    echo -e "--LOG_LEVEL LEVEL       DEBUG, INFO, WARNING, ERROR or CRITICAL (overrides DEFAULT_LOG_LEVEL in .env)"
    echo -e "-h, --help              Display this help message and exit"
    echo
    echo -e "Creates and activates the Python virtual environment, installs the prerequisites and runs"
    echo -e "expensesApiServer.py with the configuration in ./.env (see .env_PLACEHOLDER). Logs go to stdout."
}

# ===== EXECUTION =====
main "$@"
