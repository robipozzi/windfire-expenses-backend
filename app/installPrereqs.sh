source ../common.sh

# ***** Install Python modules prerequisites

# ===== MAIN FUNCTION =====
main()
{
    echo "Installing Python prerequisites..."
    if ! pip3 install -r requirements.txt; then
        echo -e "${RED}Error: Python prerequisites installation failed, see pip output above.${RESET}"
        return 1
    fi
    echo "Python prerequisites installation complete."
}

# ===== EXECUTION =====
main
