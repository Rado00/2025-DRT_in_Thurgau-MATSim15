#!/bin/bash
set -e

echo "Starting the vehicle-generation pipeline..."

########################## CHECK SETTING ###########################################
ZONE_ID="00"
NUM_VEHICLES=1

T0=0
T1=86400
CAPACITY=8
OUTPUT_FILE="01_Fleet_files/${ZONE_ID}_drt_${NUM_VEHICLES}_${CAPACITY}.xml"

########################## CONFIGURATION — EDIT THESE PATHS ###########################
# Root of the Maven project (the abmt2025/ folder of this repository)
MAVEN_PATH="INSERIRE_PATH_PROGETTO/abmt2025"
# Small (zone) network produced by 01_autoRun_Network_Cutter.sh
NETWORK_FILE="$MAVEN_PATH/src/main/create_vehicle_xml/small_networks/${ZONE_ID}_network.xml.gz"

# Conda environment setup (adapt to your system)
source INSERIRE_PATH_CONDA/etc/profile.d/conda.sh
conda activate ThurgauAnalysisEnv
#####################################################################################

python 03_generate_vehicles_from_network.py "$NETWORK_FILE" "$NUM_VEHICLES" "$T0" "$T1" "$CAPACITY" "$OUTPUT_FILE"
