#!/bin/bash

# ==============================================================================
# Script Name: Check_PortChannel_bands.sh
# Description: Checks the bandwidth of Cisco switch Port-Channels via SNMP
#              and compares them against expected values defined in a config file.
# Usage: ./Check_PortChannel_bands.sh <Target_IP> <Hostname> [-v]
# ==============================================================================

# --- Load Configuration File ---
readonly CONFIG_FILE="Check_PortChannelbands_config.sh"
# Use generic path logic or current directory
CONFIG_FILE_PATH="./${CONFIG_FILE}"

if [ -f "$CONFIG_FILE_PATH" ]; then
  # shellcheck source=./Check_PortChannel_bands_config.sh
  source "$CONFIG_FILE_PATH" "$2"
else
  echo -e "Error: Config file ${CONFIG_FILE} not found."
  exit 1
fi

# --- Variable and Array Declaration ---
readonly SNMP_OID_NAME=".1.3.6.1.2.1.31.1.1.1.1"        # ifName
readonly SNMP_OID_BAND=".1.3.6.1.2.1.31.1.1.1.15"       # ifHighSpeed
readonly SNMP_OID_DESCRIPTION=".1.3.6.1.2.1.31.1.1.1.18" # ifAlias
readonly DELIMITER=":"

# SNMP Community String (Avoid hardcoding sensitive strings in public repos)
# usage: defaults to "public" if not set in environment
readonly SNMP_COMMUNITY="${SNMP_COMMUNITY:-public}"

HOSTIP="$1"
MACHINEDOTS="$2"
check_port_list=()
check_port_band_list=()
MSG_DETAILS=""
NG_flag=0
COLOR="green"
i=0
j=0
debug=""

# --- Configuration Validation ---

# Check if hostname exists in config file
if [ ${#CHECK_CHANNEL_DATA[@]} -eq 0 ]; then
  echo -e "Error: Hostname \"${MACHINEDOTS}\" not found in config file."
  exit 1
fi

# Validate delimiter in config data
for item in "${CHECK_CHANNEL_DATA[@]}"; do
  if [[ "$item" == *"$DELIMITER"* ]]; then
    elem=$(echo "$item" | cut -d ':' -f 1)
    elem_band=$(echo "$item" | cut -d ':' -f 2)
    check_port_list+=("$elem") # Get Port Channel Name
    check_port_band_list+=("$elem_band") 
  else
    echo -e "Error: Missing CHANNEL_DATA ${item} or delimiter \"${DELIMITER}\""
    continue
  fi
done

if [ ${#check_port_list[@]} -eq 0 ]; then
  echo -e "Error: Valid port list not found for \"${MACHINEDOTS}\"."
  exit 1
fi

if [ ${#check_port_band_list[@]} -eq 0 ]; then
  echo -e "Error: Valid bandwidth list not found for \"${MACHINEDOTS}\"."
  exit 1
fi

# --- Argument Validation ---

# Check if 1st argument (IP) exists
if [ -z "$HOSTIP" ]; then
  echo "Error: Argument 1 (IP address) is missing."
  exit 1
fi

# Check if 2nd argument (Hostname) exists
if [ -z "$MACHINEDOTS" ]; then
  echo "Error: Argument 2 (Hostname) is missing."
  exit 1
fi

# Check for Debug Mode
if [ "$3" = "-v" ]; then
  echo "-Debug Mode Enabled-"
  debug="1"
fi

# --- Connectivity Check ---

function get_snmp_data() {
    local oid="$1"
    local output
    output=$(snmpwalk -c "${SNMP_COMMUNITY}" -v 2c -Ov "${HOSTIP}" "${oid}" 2>&1)
    if [ $? -ne 0 ]; then
      echo "SNMP_FAIL"
      return 1
    fi
    echo "$output"
}

# Check communication with the switch
raw_ethernet=$(get_snmp_data "$SNMP_OID_NAME")
if [ "$raw_ethernet" = "SNMP_FAIL" ]; then
  echo -e "Error: ${HOSTIP} is unreachable or SNMP failed."
  exit 1
fi

# --- Retrieve SNMP Data ---
# Using mapfile and process substitution for performance
mapfile -t list_ethernet < <(snmpwalk -c "${SNMP_COMMUNITY}" -v 2c -Ov "${HOSTIP}" "${SNMP_OID_NAME}" | sed -e's/STRING: //g' | sed -e's/INTEGER: //g' | sed -e's/"//g')
mapfile -t list_bandwidth < <(snmpwalk -c "${SNMP_COMMUNITY}" -v 2c -Ov "${HOSTIP}" "${SNMP_OID_BAND}" | sed -e's/STRING: //g' | sed -e's/INTEGER: //g' | sed -e's/Gauge32: //g'| sed -e's/"//g')
mapfile -t list_description < <(snmpwalk -c "${SNMP_COMMUNITY}" -v 2c -Ov "${HOSTIP}" "${SNMP_OID_DESCRIPTION}" | sed -e's/STRING: //g' | sed -e's/INTEGER: //g' | sed -e's/"//g')


# --- Debug Display ---
if [ "$debug" ]; then
  echo "--DATA COUNT--"
  echo "list_ethernet_data_count : ${#list_ethernet[@]}"
  echo "list_bandwidth_data_count : ${#list_bandwidth[@]}"
  echo "list_description_data_count : ${#list_description[@]}"
  echo "check_port_list_data_count: ${#check_port_list[@]}"
  echo "check_port_band_list_data_count : ${#check_port_band_list[@]}"
  echo ""
fi

# --- Data Consistency Check ---
if [ "${#list_ethernet[@]}" -ne "${#list_bandwidth[@]}" ]; then
  echo -e "Error: SNMP Data Mismatch (Name vs Bandwidth count differs)"
  exit 1
fi

if [ "${#list_ethernet[@]}" -ne "${#list_description[@]}" ]; then
  echo -e "Error: SNMP Data Mismatch (Name vs Description count differs)"
  exit 1
fi

if [ "${#check_port_list[@]}" -ne "${#check_port_band_list[@]}" ]; then
  echo -e "Error: Config Mismatch (Port vs Bandwidth count differs)"
  exit 1
fi

# Debug: Show Lists
if [ "$debug" ]; then
  echo ""
  echo "-IP-"
  echo "${HOSTIP}"
  echo ""
  echo "-HOST-"
  echo "${MACHINEDOTS}"
  echo ""
  echo "-Len-"
  echo "ether_len : ${#list_ethernet[@]}"
  echo "band_len : ${#list_bandwidth[@]}"
  echo "desc_len : ${#list_description[@]}"
  echo ""
  echo "-List-"
  for i in $(seq 1 "${#list_ethernet[@]}")
  do
    echo  "${list_ethernet[$i-1]} : ${list_bandwidth[$i-1]} : ${list_description[$i-1]} "
  done
  echo ""
  echo "-Matches-"
fi

# --- Main Processing ---
for i in "${!check_port_list[@]}"; do
  target_name="${check_port_list[$i]}"
  target_band="${check_port_band_list[$i]}"
  found_in_snmp=0
  current_band=0
  current_description=""

  # Search for target name in retrieved SNMP list
  for j in "${!list_ethernet[@]}"; do
      if [ "${list_ethernet[$j]}" = "$target_name" ]; then
        found_in_snmp=1
        current_band="${list_bandwidth[$j]}"
        current_description="${list_description[$j]}"
        break 
      fi
  done

  # --- Evaluation / Judgment ---
  if [ $found_in_snmp -eq 0 ]; then
    # Case 1: Exists in config but not in SNMP data
    NG_flag=1
    msg="${target_name}: MISSING (Not found on Switch) ${current_description}"
    MSG_DETAILS="${MSG_DETAILS} ${msg}\n"

  elif ! [[ "$current_band" =~ ^[0-9]+$ ]]; then
    # Case 2: Data is not numeric (e.g., Gauge32 error)
    NG_flag=1
    msg="${target_name}: INVALID VALUE (Value: $current_band) ${current_description}"
    MSG_DETAILS="${MSG_DETAILS} ${msg}\n"

  elif [ "$current_band" -eq "$target_band" ]; then
    # Case 3: Normal (Bandwidth matches threshold)
    msg="${target_name}: OK (Cur:${current_band} = Exp:${target_band}) ${current_description}"
    MSG_DETAILS="${MSG_DETAILS} ${msg}\n"

  elif [ "$current_band" -gt "$target_band" ]; then
    # Case 4: Notice (Bandwidth is higher than expected)
    NG_flag=2
    msg="${target_name}: NOTICE (Cur:${current_band} > Exp:${target_band}) ${current_description}"
    MSG_DETAILS="${MSG_DETAILS} ${msg}\n"

  else
    # Case 5: Error (Bandwidth is lower than expected)
    NG_flag=1
    msg="${target_name}: NG (Cur:${current_band} < Exp:${target_band}) ${current_description}"
    MSG_DETAILS="${MSG_DETAILS} ${msg}\n"
  fi
done

# --- Send Result ---
if [ $NG_flag -eq 1 ]; then
  COLOR="red"
  SUMMARY="\nPort channel bandwidth on ${MACHINEDOTS} is No Good"
elif [ $NG_flag -eq 2 ]; then
  COLOR="yellow"
  SUMMARY="\nPort channel bandwidth on ${MACHINEDOTS} is NOTICE (Bandwidth Mismatch)"
else
  COLOR="green"
  SUMMARY="\nPort channel bandwidth on ${MACHINEDOTS} is OK"
fi

# Output Result
echo -e " $(date) ${SUMMARY}\n\n${MSG_DETAILS}"
exit 0