#!/bin/bash

########################## CHECK AUTORUN SETTING ###########################################

LAST_ITERATION=100
DRT_CONFIG="Thurgau_config_DRT_M15_10.xml"

RUN_ANALYSIS=true
CLEAN_ITERATIONS=true
DELETE_EVENTS_FILE=true

BASELINE_PCT="100pct"

########################## SEQUENTIAL SIMULATION ARRAYS ###########################################
# Define arrays for SIM_ID, FLEET_FILE, SHAPE_FILE
# Position i in each array defines one simulation run.
# Simulations are submitted one after another (each waits for the previous to finish).

SIM_IDS=(
    "19_2_PhD"
    "19_3_PhD"
)

FLEET_FILES=(
    "19_drt_21_8.xml"
    "19_drt_13_8.xml"
)

SHAPE_FILES=(
    "19_ShapeFile.shp"
    "19_ShapeFile.shp"
)

########################## DRT PARAMETERS (for swissRail_08 and 10 config) ###########################################
# DRT Fare (passed to Java as system properties)
DRT_FARE_CHF="2"           # Fixed constant price DRT (CHF)
DRT_FARE_CHF_KM="0.7"        # Per-km price DRT (CHF/km)

# DRT Operational Constraints (substituted in config XML)
REJECT_IF_CONSTRAINTS_VIOLATED="true"   # true = hard constraints, false = soft constraints
MAX_WAIT_TIME="2400.0"                    # Max wait time in seconds
MAX_TRAVEL_TIME_ALPHA="4"                # maxTravelTime = alpha * unsharedRideTime + beta
MAX_TRAVEL_TIME_BETA="600.0"             # maxTravelTime shift in seconds

# Modal Split Calibration (passed to Java as system properties)
ALPHA_WALK="2.5"
ALPHA_BIKE="2.55"
ALPHA_PT="0"
ALPHA_CAR="1.6"
BETA_CAR_CITY="-0.459"


########################## CONFIGURATION — EDIT THESE PATHS ###########################################
# Root of the Maven project (the abmt2025/ folder of this repository)
MAVEN_PATH="INSERIRE_PATH_PROGETTO/abmt2025"
# Folder with the scenario input data (must contain ${DRT_CONFIG})
DATA_PATH="INSERIRE_PATH_DATI/2024_Paper2_Data/MATSim_Thurgau/Baseline_Scenario_Fixed/${BASELINE_PCT}"
# Folder with the DRT service-area shapefiles
SHAPEFILES_PATH="INSERIRE_PATH_DATI/2024_Paper2_Data/Paper2_ShapeFiles_CH1903+_LV95_easyNames"
# Where simulation outputs are written
OUTPUT_DIRECTORY_PATH="INSERIRE_PATH_DATI/2024_Paper2_Data/MATSim_Thurgau/Paper2_SimsOutputs/3_WeinfeldenFinal"
# Downstream Python analysis (used only if RUN_ANALYSIS=true)
ANALYSIS_SCRIPT="INSERIRE_PATH_ANALISI/scripts/run_all_scripts.sh"
CONFIG_INI_PATH="INSERIRE_PATH_ANALISI/config/config.ini"
# Email for SLURM job notifications
SLURM_EMAIL="INSERIRE_EMAIL_PER_NOTIFICHE_SLURM"

# NOTE: make sure Java 17 is active before running (e.g. module load, or source your Java setup).
#####################################################################################################

echo "Maven folder is set to: $MAVEN_PATH"
echo "Data folder is set to: $DATA_PATH"

# Navigate to Maven repository and build
cd "$MAVEN_PATH" || { echo "Maven path not found"; exit 1; }
mvn package || { echo "Maven build failed"; exit 1; }


########################## SEQUENTIAL SUBMISSION LOOP ###########################################

PREV_JOB_ID=""  # Will hold the job ID of the previous submission for dependency chaining

NUM_SIMS=${#SIM_IDS[@]}
echo "==========================================="
echo "Submitting $NUM_SIMS simulations sequentially"
echo "==========================================="

for (( i=0; i<NUM_SIMS; i++ )); do

    SIM_ID="${SIM_IDS[$i]}"
    FLEET_FILE="${FLEET_FILES[$i]}"
    SHAPE_FILE="${SHAPE_FILES[$i]}"

    echo ""
    echo "-------------------------------------------"
    echo "Preparing simulation $((i+1))/$NUM_SIMS: $SIM_ID"
    echo "  Fleet file : $FLEET_FILE"
    echo "  Shape file : $SHAPE_FILE"
    echo "-------------------------------------------"

    # DRT vehicles (fleet file shipped with this repository) and service-area shapefile
    DRT_VEHICLES_PATH="$MAVEN_PATH/src/main/create_vehicle_xml/01_Fleet_files/${FLEET_FILE}"
    DRT_SHAPE_FILE_PATH="$SHAPEFILES_PATH/${SHAPE_FILE}"

    # Extract filenames for substitution
    FLEET_FILENAME=$(basename "$DRT_VEHICLES_PATH" .xml)
    SHAPE_FILENAME=$(basename "$DRT_SHAPE_FILE_PATH" .shp)
    echo "  Fleet name : $FLEET_FILENAME"
    echo "  Shape name : $SHAPE_FILENAME"

    OUTPUT_SIM_NAME=DRT_${SHAPE_FILENAME}_${FLEET_FILENAME}_${SIM_ID}

    # Extract relative path automatically (everything after "MATSim_Thurgau/")
    RELATIVE_OUTPUT_PATH="${OUTPUT_DIRECTORY_PATH#*MATSim_Thurgau/}"

    # Define the path for the new temporary config file
    CONFIG_FILE_PATH="$DATA_PATH/Thurgau_config_${FLEET_FILENAME}.xml"

    # Create config by replacing placeholders in the template
    sed -e "s|\${LAST_ITERATION}|$LAST_ITERATION|g" \
        -e "s|\${DRT_VEHICLES_PATH}|$DRT_VEHICLES_PATH|g" \
        -e "s|\${DRT_SHAPE_FILE_PATH}|$DRT_SHAPE_FILE_PATH|g" \
        -e "s|\${MAX_WAIT_TIME}|$MAX_WAIT_TIME|g" \
        -e "s|\${MAX_TRAVEL_TIME_ALPHA}|$MAX_TRAVEL_TIME_ALPHA|g" \
        -e "s|\${MAX_TRAVEL_TIME_BETA}|$MAX_TRAVEL_TIME_BETA|g" \
        -e "s|\${REJECT_IF_CONSTRAINTS_VIOLATED}|$REJECT_IF_CONSTRAINTS_VIOLATED|g" \
        "$DATA_PATH/${DRT_CONFIG}" > "$CONFIG_FILE_PATH" || { echo "Config file creation failed for sim $SIM_ID"; exit 1; }

    echo "  Config created: $CONFIG_FILE_PATH"

    # Copy JAR to data directory
    cp "$MAVEN_PATH/target/abmt2025-1.0-SNAPSHOT.jar" "$DATA_PATH/abmt2025-DRT${SIM_ID}.jar"

    # Navigate to the scenario directory
    cd "$DATA_PATH"

    # Build dependency flag: if there's a previous job, wait for it
    DEPENDENCY_FLAG=""
    if [[ -n "$PREV_JOB_ID" ]]; then
        DEPENDENCY_FLAG="--dependency=afterok:${PREV_JOB_ID}"
        echo "  Will wait for job $PREV_JOB_ID to finish before starting"
    fi

    # Submit the job and capture the job ID
    JOB_SUBMISSION=$(sbatch -n 1 \
        --cpus-per-task=4 \
        --time=100:00:00 \
        --job-name="${SIM_ID}" \
        --mem-per-cpu=64G \
        --mail-type=END,FAIL \
        --mail-user=$SLURM_EMAIL \
        $DEPENDENCY_FLAG \
        --wrap=" \
        java -Xmx128G -Djava.awt.headless=true \
        -DDRT_FARE_CHF=$DRT_FARE_CHF \
        -DDRT_FARE_CHF_KM=$DRT_FARE_CHF_KM \
        -DALPHA_WALK=$ALPHA_WALK \
        -DALPHA_BIKE=$ALPHA_BIKE \
        -DALPHA_PT=$ALPHA_PT \
        -DALPHA_CAR=$ALPHA_CAR \
        -DBETA_CAR_CITY=$BETA_CAR_CITY \
        -cp abmt2025-DRT${SIM_ID}.jar abmt2025.project.mode_choice.RunSimulation_DRT \
        --config-path $CONFIG_FILE_PATH \
        --output-directory $OUTPUT_DIRECTORY_PATH \
        --output-sim-name $OUTPUT_SIM_NAME \
        && sed -i 's|^sim_output_folder *=.*|sim_output_folder = $RELATIVE_OUTPUT_PATH/$OUTPUT_SIM_NAME|' $CONFIG_INI_PATH \
        $(if $RUN_ANALYSIS; then echo "&& echo '[ANALYSIS] Starting Python analysis...' && bash $ANALYSIS_SCRIPT && echo '[ANALYSIS] Analysis complete!'"; fi) \
        $(if $CLEAN_ITERATIONS; then echo "&& echo '[CLEANUP] Waiting 90 seconds before first check...' && sleep 90 && (find $OUTPUT_DIRECTORY_PATH/$OUTPUT_SIM_NAME -type f -mmin -1 2>/dev/null | grep -q . && echo '[CLEANUP] Files modified in last minute detected. Waiting 2 more minutes...' && sleep 120 && (find $OUTPUT_DIRECTORY_PATH/$OUTPUT_SIM_NAME -type f -mmin -1 2>/dev/null | grep -q . && echo '[CLEANUP] Files still being modified. Waiting 3 more minutes for safety...' && sleep 180 && echo '[CLEANUP] Final wait complete. Proceeding with deletion.' || echo '[CLEANUP] No recent modifications detected at second check. Proceeding with deletion.') || echo '[CLEANUP] No recent modifications detected at first check. Proceeding with deletion.') && echo '[CLEANUP] Finding last iteration...' && ACTUAL_LAST_ITER=\$(ls -d $OUTPUT_DIRECTORY_PATH/$OUTPUT_SIM_NAME/ITERS/it.* 2>/dev/null | sed 's/.*it\\.//' | sort -n | tail -1) && echo \"[CLEANUP] Last iteration found: it.\$ACTUAL_LAST_ITER\" && echo '[CLEANUP] Deleting all iteration folders except the last one...' && for iter_dir in $OUTPUT_DIRECTORY_PATH/$OUTPUT_SIM_NAME/ITERS/it.*; do iter_num=\$(basename \$iter_dir | sed 's/it\\.//' ); if [ \"\$iter_num\" != \"\$ACTUAL_LAST_ITER\" ]; then echo \"[CLEANUP] Removing iteration \$iter_num...\" && rm -rf \$iter_dir; fi; done && echo '[CLEANUP] Iteration folders deleted. Remaining:' && ls $OUTPUT_DIRECTORY_PATH/$OUTPUT_SIM_NAME/ITERS/ $(if $DELETE_EVENTS_FILE; then echo "&& echo '[CLEANUP] DELETE_EVENTS_FILE=true, removing large event files...' && [ -f $OUTPUT_DIRECTORY_PATH/$OUTPUT_SIM_NAME/ITERS/it.\$ACTUAL_LAST_ITER/\$ACTUAL_LAST_ITER.events.xml.gz ] && echo \"[CLEANUP] Deleting it.\$ACTUAL_LAST_ITER/\$ACTUAL_LAST_ITER.events.xml.gz...\" && rm -f $OUTPUT_DIRECTORY_PATH/$OUTPUT_SIM_NAME/ITERS/it.\$ACTUAL_LAST_ITER/\$ACTUAL_LAST_ITER.events.xml.gz || echo '[CLEANUP] File events.xml.gz not found in last iteration, skipping.' && [ -f $OUTPUT_DIRECTORY_PATH/$OUTPUT_SIM_NAME/output_events.xml.gz ] && echo '[CLEANUP] Deleting output_events.xml.gz...' && rm -f $OUTPUT_DIRECTORY_PATH/$OUTPUT_SIM_NAME/output_events.xml.gz || echo '[CLEANUP] File output_events.xml.gz not found, skipping.'"; else echo "&& echo '[CLEANUP] DELETE_EVENTS_FILE=false, keeping event files.'"; fi) && echo '[CLEANUP] Cleanup complete!'"; fi) \
        ")

    # Extract Job ID from sbatch output ("Submitted batch job XXXXXXX")
    PREV_JOB_ID=$(echo "$JOB_SUBMISSION" | awk '{print $NF}')

    echo "  Submitted job ID: $PREV_JOB_ID  (name: $SIM_ID)"

done

echo ""
echo "==========================================="
echo "All $NUM_SIMS simulations submitted!"
echo "They will run one after another."
echo "Use 'squeue -u \$(whoami)' to monitor progress."
echo "==========================================="
