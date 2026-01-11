#!/bin/bash
# ==============================================================================
# Config File for Check_PortChannel_bands.sh
# Define expected Port-Channel bandwidths per hostname.
# Format: "PortName:Bandwidth(Mbps)"
# ==============================================================================

case $1 in
    core-switch-01)
        # Example for Core Switch
        readonly CHECK_CHANNEL_DATA=(
            "Po1:1000"
            "Po2:2000"
            "Po3:2000"
            "Po4:1000"
            "Po5:1000"
        )
        ;;
    access-switch-floor1)
        # Example for Access Switch
        readonly CHECK_CHANNEL_DATA=(
            "Po1:1000"
            "Po2:1000"
            "Po10:1000"
        )
        ;;
    dist-switch-hq)
        # Example for Distribution Switch
        readonly CHECK_CHANNEL_DATA=(
            "Po1:1000"
            "Po2:1000"
            "Po3:1000"
            "Po4:1000"
            "Po5:1000"
        )
        ;;
    *)
        # Default empty array if hostname matches none
        readonly CHECK_CHANNEL_DATA=()
        ;;
esac