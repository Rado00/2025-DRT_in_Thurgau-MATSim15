#!/bin/bash

########################## CONFIGURATION — EDIT THESE PATHS ##########################
# Root of the Maven project (the abmt2025/ folder of this repository)
MAVEN_PATH="INSERIRE_PATH_PROGETTO/abmt2025"
# Folder with the input data (network, shapefiles)
DATA_PATH="INSERIRE_PATH_DATI/2024_Paper2_Data"
# NOTE: ensure Java 17 is active. Optional: export MAVEN_OPTS="-Xmx2G -XX:MaxMetaspaceSize=512M"
#####################################################################################

echo "Maven folder is set to: $MAVEN_PATH"
echo "Data folder is set to: $DATA_PATH"

# Navigate to Maven repository and build
cd "$MAVEN_PATH" || { echo "Maven path not found"; exit 1; }
mvn package || { echo "Maven build failed"; exit 1; }

# Set paths
SHAPEFILE_PATH="$DATA_PATH/Paper2_ShapeFiles_CH1903+_LV95_easyNames/00_ShapeFile.shp"
INPUT_NETWORK="$DATA_PATH/MATSim_Thurgau/Baseline_Scenario_Fixed/100pct/network.xml.gz"
OUTPUT_NETWORK="$MAVEN_PATH/src/main/create_vehicle_xml/small_networks/00_network.xml.gz"

# Compile the Java clipping tool
javac -cp "$MAVEN_PATH/target/abmt2025-1.0-SNAPSHOT.jar" -d "$MAVEN_PATH/target" "$MAVEN_PATH/src/main/java/abmt2025/project/utils/cutNetwork.java" || { echo "Compilation failed"; exit 1; }

# Run the clipping tool
java -cp "$MAVEN_PATH/target/abmt2025-1.0-SNAPSHOT.jar:$MAVEN_PATH/target" abmt2025.project.utils.cutNetwork "$INPUT_NETWORK" "$SHAPEFILE_PATH" "$OUTPUT_NETWORK" || { echo "Java clipping failed"; exit 1; }

echo "Clipped network written to: $OUTPUT_NETWORK"
echo "Cut Network"
