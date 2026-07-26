#!/bin/bash

########################## CHECK AUTORUN SETTING ###########################################

LAST_ITERATION=4 # Set number of iterations dynamically (can also do: LAST_ITERATION=$1)
BASELINE_CONFIG="Thurgau_config_base_M15_10.xml"

RUN_ANALYSIS=true
CLEAN_ITERATIONS=true
DELETE_EVENTS_FILE=true

BASELINE_PCT="1pct"

SIM_ID="testClean_tt_an" # TO RUN PARALLEL SIMS AND CHANGE OUTPUT FOLDER
OUTPUT_SIM_NAME=BaselineCalibration_${SIM_ID}

########################## BASELINE PARAMETERS ###########################################
# Modal Split Calibration (passed to Java as system properties)
ALPHA_WALK="1.4"
ALPHA_BIKE="1.5"
ALPHA_PT="0"
ALPHA_CAR="1.4"
BETA_CAR_CITY="-0.2"


########################## CONFIGURATION — EDIT THESE PATHS ###########################################
# Root of the Maven project (the abmt2025/ folder of this repository)
MAVEN_PATH="INSERIRE_PATH_PROGETTO/abmt2025"
# Folder with the baseline scenario input data (must contain ${BASELINE_CONFIG})
DATA_PATH="INSERIRE_PATH_DATI/2024_Paper2_Data/MATSim_Thurgau/Baseline_Scenario/${BASELINE_PCT}"
# Where simulation outputs are written
OUTPUT_DIRECTORY_PATH="INSERIRE_PATH_DATI/2024_Paper2_Data/MATSim_Thurgau/Paper2_SimsOutputs/1_ModalSplitCalibration"
# Downstream Python analysis (used only if RUN_ANALYSIS=true)
ANALYSIS_SCRIPT="INSERIRE_PATH_ANALISI/scripts/run_all_scripts.sh"
CONFIG_INI_PATH="INSERIRE_PATH_ANALISI/config/config.ini"
# Email for SLURM job notifications
SLURM_EMAIL="INSERIRE_EMAIL_PER_NOTIFICHE_SLURM"

# NOTE: make sure Java 17 is active before running (e.g. module load, or source your Java setup).
# Optional Maven memory tuning: export MAVEN_OPTS="-Xmx2G -XX:MaxMetaspaceSize=512M"
#####################################################################################################

echo "Maven folder is set to: $MAVEN_PATH"
echo "Data folder is set to: $DATA_PATH"

# Navigate to Maven repository
cd "$MAVEN_PATH" || { echo "Maven path not found"; exit 1; }

# Package the Maven project
mvn package || { echo "Maven build failed"; exit 1; }

# Extract relative path automatically (everything after "MATSim_Thurgau/")
RELATIVE_OUTPUT_PATH="${OUTPUT_DIRECTORY_PATH#*MATSim_Thurgau/}"


########################## CREATE UNIQUE CONFIG AND JAR ###########################################

# Define the path for the new temporary config file
CONFIG_FILE_PATH="$DATA_PATH/Thurgau_config_base.xml"

# Create config by replacing placeholders in the template
sed -e "s|\${LAST_ITERATION}|$LAST_ITERATION|g" \
    "$DATA_PATH/${BASELINE_CONFIG}" > "$CONFIG_FILE_PATH" || { echo "Config file creation failed"; exit 1; }

echo "Created config file with $LAST_ITERATION iterations: $CONFIG_FILE_PATH"

# USE YOUR JAR NAME IN THE FIRST STRING. CHANGE THE NUMBER OF THE SECOND STRING IF RUNNING SIMULATIONS IN PARALLEL
cp "$MAVEN_PATH/target/abmt2025-1.0-SNAPSHOT.jar" "$DATA_PATH/abmt2025-Baseline${SIM_ID}.jar"

# Navigate to the scenario directory
cd "$DATA_PATH"


########################## SUBMIT THE JOB ###########################################
# SENDS SIMS
#
# Execution order:
# 1. Run MATSim simulation
# 2. Update config.ini with simulation output path
# 3. Run Python analysis (if RUN_ANALYSIS=true) - BEFORE cleanup so files are available
# 4. Clean up iterations and events (if CLEAN_ITERATIONS=true)

sbatch -n 1 \
    --cpus-per-task=4 \
    --time=200:00:00 \
    --job-name="${SIM_ID}" \
    --mem-per-cpu=64G \
    --mail-type=END,FAIL \
    --mail-user=$SLURM_EMAIL \
    --wrap=" \
    java -Xmx128G \
    -DALPHA_WALK=$ALPHA_WALK \
    -DALPHA_BIKE=$ALPHA_BIKE \
    -DALPHA_PT=$ALPHA_PT \
    -DALPHA_CAR=$ALPHA_CAR \
    -DBETA_CAR_CITY=$BETA_CAR_CITY \
    -cp abmt2025-Baseline${SIM_ID}.jar abmt2025.project.mode_choice.RunSimulation_Baseline \
    --config-path $CONFIG_FILE_PATH \
    --output-directory $OUTPUT_DIRECTORY_PATH \
    --output-sim-name ${OUTPUT_SIM_NAME} \
    && sed -i 's|^sim_output_folder *=.*|sim_output_folder = $RELATIVE_OUTPUT_PATH/${OUTPUT_SIM_NAME}|' $CONFIG_INI_PATH \
    $(if $RUN_ANALYSIS; then echo "&& echo '[ANALYSIS] Starting Python analysis...' && bash $ANALYSIS_SCRIPT && echo '[ANALYSIS] Analysis complete!'"; fi) \
    $(if $CLEAN_ITERATIONS; then echo "&& echo '[CLEANUP] Waiting 90 seconds before first check...' && sleep 90 && (find $OUTPUT_DIRECTORY_PATH/${OUTPUT_SIM_NAME} -type f -mmin -1 2>/dev/null | grep -q . && echo '[CLEANUP] Files modified in last minute detected. Waiting 2 more minutes...' && sleep 120 && (find $OUTPUT_DIRECTORY_PATH/${OUTPUT_SIM_NAME} -type f -mmin -1 2>/dev/null | grep -q . && echo '[CLEANUP] Files still being modified. Waiting 3 more minutes for safety...' && sleep 180 && echo '[CLEANUP] Final wait complete. Proceeding with deletion.' || echo '[CLEANUP] No recent modifications detected at second check. Proceeding with deletion.') || echo '[CLEANUP] No recent modifications detected at first check. Proceeding with deletion.') && echo '[CLEANUP] Finding last iteration...' && ACTUAL_LAST_ITER=\$(ls -d $OUTPUT_DIRECTORY_PATH/${OUTPUT_SIM_NAME}/ITERS/it.* 2>/dev/null | sed 's/.*it\\.//' | sort -n | tail -1) && echo \"[CLEANUP] Last iteration found: it.\$ACTUAL_LAST_ITER\" && echo '[CLEANUP] Deleting all iteration folders except the last one...' && for iter_dir in $OUTPUT_DIRECTORY_PATH/${OUTPUT_SIM_NAME}/ITERS/it.*; do iter_num=\$(basename \$iter_dir | sed 's/it\\.//' ); if [ \"\$iter_num\" != \"\$ACTUAL_LAST_ITER\" ]; then echo \"[CLEANUP] Removing iteration \$iter_num...\" && rm -rf \$iter_dir; fi; done && echo '[CLEANUP] Iteration folders deleted. Remaining:' && ls $OUTPUT_DIRECTORY_PATH/${OUTPUT_SIM_NAME}/ITERS/ $(if $DELETE_EVENTS_FILE; then echo "&& echo '[CLEANUP] DELETE_EVENTS_FILE=true, removing large event files...' && [ -f $OUTPUT_DIRECTORY_PATH/${OUTPUT_SIM_NAME}/ITERS/it.\$ACTUAL_LAST_ITER/\$ACTUAL_LAST_ITER.events.xml.gz ] && echo \"[CLEANUP] Deleting it.\$ACTUAL_LAST_ITER/\$ACTUAL_LAST_ITER.events.xml.gz...\" && rm -f $OUTPUT_DIRECTORY_PATH/${OUTPUT_SIM_NAME}/ITERS/it.\$ACTUAL_LAST_ITER/\$ACTUAL_LAST_ITER.events.xml.gz || echo '[CLEANUP] File events.xml.gz not found in last iteration, skipping.' && [ -f $OUTPUT_DIRECTORY_PATH/${OUTPUT_SIM_NAME}/output_events.xml.gz ] && echo '[CLEANUP] Deleting output_events.xml.gz...' && rm -f $OUTPUT_DIRECTORY_PATH/${OUTPUT_SIM_NAME}/output_events.xml.gz || echo '[CLEANUP] File output_events.xml.gz not found, skipping.'"; else echo "&& echo '[CLEANUP] DELETE_EVENTS_FILE=false, keeping event files.'"; fi) && echo '[CLEANUP] Cleanup complete!'"; fi)
    "

echo "Simulation submitted"
