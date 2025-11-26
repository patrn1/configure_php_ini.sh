#!/bin/bash

PHP_VERSION=""
FPM_INI_PATH=""
FPM_SERVICE_NAME=""
CONFIG_TO_SET=$1
TARGET_VALUE=$2

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m'

echo -e "${YELLOW}--- Starting ---${NC}"

get_php_version() {
    php_output=$(php -v 2>/dev/null)
    if [[ $? -ne 0 ]]; then
        echo ""
        return
    fi
    echo "$php_output" | head -n 1 | awk '{print $2}' | cut -d '-' -f 1 | cut -d '.' -f 1,2
}

PHP_VERSION=$(get_php_version)

if [[ -z "$PHP_VERSION" ]]; then
    echo -e "${RED}Error: Could not determine PHP version using 'php -v'. Is PHP installed and in PATH? Exiting.${NC}"
    exit 1
fi

get_fpm_ini_path() {
    CLI_INI_PATH=$(php -i 2>/dev/null | grep -E "^Loaded Configuration File" | awk '{print $NF}')
    
    if [[ -z "$CLI_INI_PATH" ]]; then
        echo "/etc/php/${PHP_VERSION}/fpm/php.ini"
        return
    fi
    
    FPM_INI_PATH_INFERRED="${CLI_INI_PATH/cli\/php.ini/fpm\/php.ini}"
    
    echo "$FPM_INI_PATH_INFERRED"
}

FPM_INI_PATH=$(get_fpm_ini_path)
FPM_SERVICE_NAME="php${PHP_VERSION}-fpm"

echo -e "${GREEN}Detected PHP Version:${NC} ${PHP_VERSION}"
echo -e "Inferred FPM Config Path: ${FPM_INI_PATH}"
echo -e "Target service for restart: ${FPM_SERVICE_NAME}"

echo -e "${YELLOW}WARNING: This script targets the FPM configuration inferred from CLI. Verify Nginx uses: ${FPM_SERVICE_NAME}${NC}"

if [[ ! -f "$FPM_INI_PATH" ]]; then
    echo -e "${RED}Error: FPM Configuration file not found at ${FPM_INI_PATH}.${NC}"
    echo -e "${RED}Please ensure PHP ${PHP_VERSION}-fpm is installed and the directory structure is standard.${NC}"
    exit 1
fi

echo -e "${YELLOW}Setting ${CONFIG_TO_SET} = ${TARGET_VALUE} in ${FPM_INI_PATH}...${NC}"

echo -e "${YELLOW}Updating php.ini...${NC}"

pattern="^[;[:space:]]*${CONFIG_TO_SET}[[:space:]]*="

if grep -qE "$pattern" "$FPM_INI_PATH"; then
    echo -e "${YELLOW}Entry exists — updating it...${NC}"
    sed -i -E "s|$pattern.*|${CONFIG_TO_SET} = ${TARGET_VALUE}|" "$FPM_INI_PATH"
else
    echo -e "${YELLOW}Entry does not exist — appending...${NC}"
    echo "${CONFIG_TO_SET} = ${TARGET_VALUE}" >> "$FPM_INI_PATH"
fi

echo -e "${YELLOW}Restarting ${FPM_SERVICE_NAME} to apply changes...${NC}"

service "${FPM_SERVICE_NAME}" restart 

echo -e "Using service manager: ${MANAGER}"
eval "$RESTART_COMMAND"

if [[ $? -eq 0 ]]; then
    echo -e "${GREEN}Service ${FPM_SERVICE_NAME} restarted successfully.${NC}"
    echo -e "${GREEN}Your web server should now be updated ('<?' instead of '<?php').${NC}"
else
    echo -e "${RED}Warning: Failed to restart service ${FPM_SERVICE_NAME} using ${MANAGER}.${NC}"
    if [[ "$MANAGER" == "systemctl" ]]; then
        MANUAL_CMD="systemctl restart ${FPM_SERVICE_NAME}"
    else
        MANUAL_CMD="service ${FPM_SERVICE_NAME} restart"
    fi
    echo -e "${RED}Please check system logs or run '${MANUAL_CMD}' manually.${NC}"
    exit 1
fi

echo -e "${YELLOW}--- Script Finished ---${NC}"
