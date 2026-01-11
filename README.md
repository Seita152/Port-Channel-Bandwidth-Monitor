# Port-Channel Bandwidth Monitor

## Overview
This shell script monitors the bandwidth of Port-Channels on Cisco switches via SNMP. 
It compares the current bandwidth against expected values defined in a configuration file. This helps in detecting degraded links within a bundle (e.g., LACP link failures).

## Features
- **SNMP Integration**: Uses `snmpwalk` to fetch interface names, bandwidth, and descriptions.
- **Configurable Thresholds**: Expected bandwidths are defined per hostname in a separate config file.
- **Status Reporting**:
  - **OK**: Bandwidth matches the expectation.
  - **NOTICE**: Bandwidth is higher than expected (configuration mismatch).
  - **NG**: Bandwidth is lower than expected (potential link failure).
- **Process Substitution**: Uses `mapfile` and process substitution for efficient data parsing.

## Prerequisites
- `net-snmp-utils` (for `snmpwalk`)
- `bash` (version 4.0 or higher recommended for `mapfile`)

## Usage

```bash
./Check_PortChannel_bands.sh <Target_IP> <Hostname> [-v]
```

- Target_IP: IP address of the switch.
- Hostname: The hostname key defined in the config file.
- -v: (Optional) Verbose debug mode.

## Example

```bash
./Check_PortChannelbands.sh 192.168.1.1 core-switch-01
```

## Configuration
Edit Check_PortChannel_bandsconfig.sh to define the expected bandwidth for each switch.

```bash
case $1 in
    core-switch-01)
        readonly CHECK_CHANNEL_DATA=(
            "Po1:2000"  # Expecting 2000 Mbps
            "Po2:1000"  # Expecting 1000 Mbps
        )
        ;;
```

## Security Note
The SNMP community string defaults to public. In a production environment, set the SNMP_COMMUNITY environment variable or modify the script to handle secrets securely.