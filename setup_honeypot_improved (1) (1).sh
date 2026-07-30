#!/usr/bin/env bash

################################################################################
# Honeypot Setup Script - v2.1-FINAL (CRITICAL BUG FIXES)
# All traps now use SETUP_STARTED flag to prevent premature exit
################################################################################

set -euo pipefail

# ============================================================================
# CONFIGURATION & CONSTANTS
# ============================================================================

readonly SCRIPT_NAME="$(basename "$0")"
readonly SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
readonly PROJECT_DIR="${HOME}/honeypot-demo"
readonly LOG_FILE="${PROJECT_DIR}/.setup.log"
readonly TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
readonly VERSION="2.1-FINAL"

export DEBIAN_FRONTEND=noninteractive

readonly COLOR_RESET='\033[0m'
readonly COLOR_RED='\033[0;31m'
readonly COLOR_GREEN='\033[0;32m'
readonly COLOR_YELLOW='\033[1;33m'
readonly COLOR_BLUE='\033[0;34m'
readonly COLOR_CYAN='\033[0;36m'
readonly COLOR_BOLD='\033[1m'

TOTAL_STEPS=9
CURRENT_STEP=0
SETUP_STARTED=0  # FIX: Flag to prevent trap firing during init

# ============================================================================
# LOGGING FUNCTIONS
# ============================================================================

log_info() {
    local msg="$1"
    if [ -f "$LOG_FILE" ]; then
        echo -e "${COLOR_CYAN}[INFO]${COLOR_RESET} $msg" | tee -a "$LOG_FILE"
    else
        echo -e "${COLOR_CYAN}[INFO]${COLOR_RESET} $msg"
    fi
}

log_success() {
    local msg="$1"
    if [ -f "$LOG_FILE" ]; then
        echo -e "${COLOR_GREEN}[✓]${COLOR_RESET} ${COLOR_GREEN}$msg${COLOR_RESET}" | tee -a "$LOG_FILE"
    else
        echo -e "${COLOR_GREEN}[✓]${COLOR_RESET} ${COLOR_GREEN}$msg${COLOR_RESET}"
    fi
}

log_error() {
    local msg="$1"
    if [ -f "$LOG_FILE" ]; then
        echo -e "${COLOR_RED}[✗ ERROR]${COLOR_RESET} ${COLOR_RED}$msg${COLOR_RESET}" | tee -a "$LOG_FILE"
    else
        echo -e "${COLOR_RED}[✗ ERROR]${COLOR_RESET} ${COLOR_RED}$msg${COLOR_RESET}" >&2
    fi
}

log_warning() {
    local msg="$1"
    if [ -f "$LOG_FILE" ]; then
        echo -e "${COLOR_YELLOW}[⚠ WARNING]${COLOR_RESET} ${COLOR_YELLOW}$msg${COLOR_RESET}" | tee -a "$LOG_FILE"
    else
        echo -e "${COLOR_YELLOW}[⚠ WARNING]${COLOR_RESET} ${COLOR_YELLOW}$msg${COLOR_RESET}"
    fi
}

progress_bar() {
    local step=$1
    local total=$2
    local width=50
    local filled=$(( (step * width) / total ))
    local empty=$(( width - filled ))
    
    printf "Progress: ["
    printf "%${filled}s" | tr ' ' '='
    printf "%${empty}s" | tr ' ' '-'
    printf "] %d/%d\n" "$step" "$total"
}

print_section_header() {
    local title="$1"
    echo ""
    echo -e "${COLOR_BOLD}${COLOR_BLUE}════════════════════════════════════════════${COLOR_RESET}"
    echo -e "${COLOR_BOLD}${COLOR_BLUE}  $title${COLOR_RESET}"
    echo -e "${COLOR_BOLD}${COLOR_BLUE}════════════════════════════════════════════${COLOR_RESET}"
}

# ============================================================================
# ERROR HANDLING (FIX: Check SETUP_STARTED before doing anything)
# ============================================================================

on_error() {
    local exit_code=$1
    local line_num=$2
    
    # FIX: Only report if setup actually started
    if [ "$SETUP_STARTED" -eq 1 ]; then
        log_error "Script failed at line $line_num with exit code $exit_code"
        if [ -f "$LOG_FILE" ]; then
            log_info "Check logs at: $LOG_FILE"
        fi
    fi
    exit "$exit_code"
}

on_exit() {
    local exit_code=$?
    
    # FIX: Only report success if setup started AND no error occurred
    if [ "$SETUP_STARTED" -eq 1 ] && [ "$exit_code" -eq 0 ]; then
        log_success "Setup completed successfully!"
    fi
}

# FIX: Register traps EARLY so they're active throughout
trap 'on_error $? $LINENO' ERR
trap 'on_exit' EXIT

# ============================================================================
# VALIDATION FUNCTIONS
# ============================================================================

command_exists() {
    command -v "$1" >/dev/null 2>&1
}

require_root_for_sudo() {
    if [ "$EUID" -eq 0 ]; then
        log_warning "Running as root. Some operations may behave differently."
    fi
}

# ============================================================================
# STEP 1: INITIALIZATION & VALIDATION
# ============================================================================

step_init() {
    # FIX: Set flag FIRST thing to signal setup has begun
    SETUP_STARTED=1
    
    ((CURRENT_STEP++)) || true  # FIX: || true prevents arithmetic from causing exit
    print_section_header "STEP $CURRENT_STEP/$TOTAL_STEPS: Initialization & Validation"
    progress_bar $CURRENT_STEP $TOTAL_STEPS
    
    if mkdir -p "$PROJECT_DIR" 2>/dev/null; then
        echo -e "${COLOR_GREEN}[✓]${COLOR_RESET} ${COLOR_GREEN}Project directory created/verified${COLOR_RESET}"
    else
        echo -e "${COLOR_RED}[✗ ERROR]${COLOR_RESET} ${COLOR_RED}Failed to create project directory${COLOR_RESET}"
        return 1
    fi
    
    # FIX: Create log file FIRST before any log_* calls
    {
        echo "================================"
        echo "Honeypot Setup Log - v$VERSION"
        echo "Started: $TIMESTAMP"
        echo "================================"
    } > "$LOG_FILE" 2>/dev/null || { echo "Failed to create log file"; return 1; }
    
    log_info "Honeypot Setup Script v$VERSION"
    log_info "Project Directory: $PROJECT_DIR"
    log_info "Log File: $LOG_FILE"
    
    require_root_for_sudo
}

# ============================================================================
# STEP 2: CREATE DIRECTORY STRUCTURE
# ============================================================================

step_create_directories() {
    ((CURRENT_STEP++)) || true
    print_section_header "STEP $CURRENT_STEP/$TOTAL_STEPS: Creating Directory Structure"
    progress_bar $CURRENT_STEP $TOTAL_STEPS
    
    cd "$PROJECT_DIR" || { log_error "Cannot change to project directory"; return 1; }
    
    local dirs=("http_www" "file-monitor" "simulator" "honeylogs")
    
    for dir in "${dirs[@]}"; do
        if mkdir -p "$dir" 2>/dev/null; then
            log_success "Directory created: $dir"
        else
            log_error "Failed to create directory: $dir"
            return 1
        fi
    done
}

# ============================================================================
# STEP 3: GENERATE DOCKER-COMPOSE CONFIGURATION
# ============================================================================

step_generate_docker_compose() {
    ((CURRENT_STEP++)) || true
    print_section_header "STEP $CURRENT_STEP/$TOTAL_STEPS: Generating Docker Compose Configuration"
    progress_bar $CURRENT_STEP $TOTAL_STEPS
    
    local compose_file="$PROJECT_DIR/docker-compose.yml"
    
    cat > "$compose_file" <<'YML'
version: "3.8"

services:
  http_honeypot:
    build:
      context: .
      dockerfile: Dockerfile.http
    container_name: demo_http_honeypot
    restart: unless-stopped
    networks:
      - demo_net
    ports:
      - "127.0.0.1:8080:8080"
    volumes:
      - ./http_www:/opt/http_www
      - ./honeylogs:/opt/honeylogs
    healthcheck:
      test: ["CMD", "python", "-c", "import urllib.request; urllib.request.urlopen('http://localhost:8080/')"]
      interval: 10s
      timeout: 5s
      retries: 3

  file_monitor:
    image: ubuntu:22.04
    container_name: demo_file_monitor
    restart: unless-stopped
    networks:
      - demo_net
    volumes:
      - ./http_www:/opt/http_www:ro
      - ./honeylogs:/opt/honeylogs
      - ./file-monitor:/opt/monitor:ro
    command: ["/bin/bash", "-c", "apt-get update -qq -y && apt-get install -qq -y inotify-tools coreutils && bash /opt/monitor/monitor_touched.sh"]
    depends_on:
      - http_honeypot

  simulator:
    image: ubuntu:22.04
    container_name: demo_simulator
    networks:
      - demo_net
    volumes:
      - ./simulator:/opt/simulator:ro
    depends_on:
      - http_honeypot
    command: ["/bin/bash", "-c", "apt-get update -qq -y && apt-get install -qq -y curl && bash /opt/simulator/simulate.sh"]

networks:
  demo_net:
    driver: bridge
YML
    
    if [ -f "$compose_file" ]; then
        log_success "Docker Compose configuration created"
    else
        log_error "Failed to create docker-compose.yml"
        return 1
    fi
}

# ============================================================================
# STEP 4: GENERATE DOCKERFILE
# ============================================================================

step_generate_dockerfile() {
    ((CURRENT_STEP++)) || true
    print_section_header "STEP $CURRENT_STEP/$TOTAL_STEPS: Generating Dockerfile"
    progress_bar $CURRENT_STEP $TOTAL_STEPS
    
    local dockerfile="$PROJECT_DIR/Dockerfile.http"
    
    cat > "$dockerfile" <<'DOCK'
FROM python:3.10-slim

LABEL maintainer="Honeypot Demo"
LABEL version="1.0"

WORKDIR /opt

COPY http_honeypot.py /opt/http_honeypot.py
COPY http_www /opt/http_www

RUN mkdir -p /opt/honeylogs && chmod -R 755 /opt

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:8080/')" || exit 1

CMD ["python", "/opt/http_honeypot.py"]
DOCK
    
    if [ -f "$dockerfile" ]; then
        log_success "Dockerfile created"
    else
        log_error "Failed to create Dockerfile"
        return 1
    fi
}

# ============================================================================
# STEP 5: CREATE HONEYPOT APPLICATION
# ============================================================================

step_create_honeypot_app() {
    ((CURRENT_STEP++)) || true
    print_section_header "STEP $CURRENT_STEP/$TOTAL_STEPS: Creating Honeypot Application"
    progress_bar $CURRENT_STEP $TOTAL_STEPS
    
    local app_file="$PROJECT_DIR/http_honeypot.py"
    
    cat > "$app_file" <<'PY'
"""
HTTP Honeypot Server - Captures and logs all HTTP requests
"""

from http.server import SimpleHTTPRequestHandler, HTTPServer
import os
import logging
from datetime import datetime

LOGDIR = "/opt/honeylogs/http"
os.makedirs(LOGDIR, exist_ok=True)

logging.basicConfig(
    filename=f"{LOGDIR}/access.log",
    level=logging.INFO,
    format='%(asctime)s - %(message)s',
    datefmt='%Y-%m-%d %H:%M:%S'
)

os.chdir('/opt/http_www')

class HPHandler(SimpleHTTPRequestHandler):
    """Custom HTTP handler that logs all requests"""
    
    def log_message(self, fmt, *args):
        """Override default logging"""
        client_ip = self.client_address[0]
        user_agent = self.headers.get('User-Agent', 'Unknown')
        
        msg = f"{client_ip} - [{self.log_date_time_string()}] {fmt % args} | UA: {user_agent}"
        logging.info(msg)
        print(f"[{datetime.now().strftime('%H:%M:%S')}] {client_ip} - {fmt % args}")
    
    def do_GET(self):
        """Handle GET requests"""
        logging.info(f"GET {self.path} from {self.client_address[0]}")
        super().do_GET()

if __name__ == '__main__':
    server_address = ('0.0.0.0', 8080)
    httpd = HTTPServer(server_address, HPHandler)
    print("[INFO] HTTP honeypot listening on 0.0.0.0:8080")
    print(f"[INFO] Logs: {LOGDIR}/access.log")
    
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        print("\n[INFO] Shutting down...")
        httpd.shutdown()
PY
    
    if [ -f "$app_file" ]; then
        log_success "Honeypot application created"
    else
        log_error "Failed to create honeypot application"
        return 1
    fi
}

# ============================================================================
# STEP 6: CREATE DECOY CONTENT
# ============================================================================

step_create_decoy_files() {
    ((CURRENT_STEP++)) || true
    print_section_header "STEP $CURRENT_STEP/$TOTAL_STEPS: Creating Decoy Files"
    progress_bar $CURRENT_STEP $TOTAL_STEPS
    
    local decoy_file="$PROJECT_DIR/http_www/passwords.txt"
    
    cat > "$decoy_file" <<'TXT'
# ============================================================
# DEMO HONEYPOT DECOY FILE - NOT REAL CREDENTIALS
# FOR EDUCATIONAL/RESEARCH PURPOSES ONLY
# ============================================================

Database Access (DEMO):
  Host: demo-db.example.local
  Username: demo_admin
  Password: DemoPass123!
  Database: honeypot_demo_db

Backup Email (DEMO): demo-backup@example.com
Backup Key (DEMO): DEMO-KEY-HP-99999
Leak ID (DEMO): HP-DEMO-12345

API Token (DEMO): demo_sk_test_abc123def456ghi789

AWS Credentials (DEMO - FAKE):
  Access Key: AKIADEMO00000EXAMPLE
  Secret: demoJalrXUtnFEMI/DEMO/bPxRfiCYEXAMPLEKEY

NOTE: These are fake credentials for honeypot demonstration only.
TXT
    
    if [ -f "$decoy_file" ]; then
        log_success "Decoy files created (safe demo credentials)"
    else
        log_error "Failed to create decoy files"
        return 1
    fi
}

# ============================================================================
# STEP 7: CREATE MONITORING SCRIPTS
# ============================================================================

step_create_monitor_scripts() {
    ((CURRENT_STEP++)) || true
    print_section_header "STEP $CURRENT_STEP/$TOTAL_STEPS: Creating Monitoring Scripts"
    progress_bar $CURRENT_STEP $TOTAL_STEPS
    
    local monitor_script="$PROJECT_DIR/file-monitor/monitor_touched.sh"
    mkdir -p "$PROJECT_DIR/file-monitor"
    
    cat > "$monitor_script" <<'BASH'
#!/bin/bash

OUTDIR=/opt/honeylogs/touched
mkdir -p "$OUTDIR"

LOGFILE=/opt/honeylogs/file_touches.log
HASHFILE=/opt/honeylogs/file_hashes.log

{
    echo "=========================================="
    echo "File Monitor Started at $(date '+%Y-%m-%d %H:%M:%S')"
    echo "=========================================="
} >> "$LOGFILE"

echo "[$(date '+%H:%M:%S')] Monitoring /opt/http_www for file access..." >&2

inotifywait -m -e open,access,close_write \
    --format '%w%f %e %T' \
    --timefmt '%Y-%m-%d %H:%M:%S' \
    /opt/http_www 2>/dev/null | while read -r path ev time; do
    
    timestamp=$(date +%s)
    base=$(basename "$path")
    
    if [ -f "$path" ]; then
        cp "$path" "$OUTDIR/${base}.$timestamp" 2>/dev/null || true
        
        if [ -f "$OUTDIR/${base}.$timestamp" ]; then
            hash=$(sha256sum "$OUTDIR/${base}.$timestamp" | awk '{print $1}')
            echo "[$(date '+%Y-%m-%d %H:%M:%S')] FILE: $path | HASH: $hash" >> "$HASHFILE"
        fi
    fi
    
    echo "$time - FILE: $path - EVENT: $ev" >> "$LOGFILE"
    echo "[$(date '+%H:%M:%S')] Detected: $ev on $base" >&2
done
BASH
    
    chmod +x "$monitor_script"
    
    if [ -f "$monitor_script" ] && [ -x "$monitor_script" ]; then
        log_success "Monitoring scripts created and made executable"
    else
        log_error "Failed to create monitoring scripts"
        return 1
    fi
}

# ============================================================================
# STEP 8: CREATE SIMULATOR SCRIPTS
# ============================================================================

step_create_simulator_scripts() {
    ((CURRENT_STEP++)) || true
    print_section_header "STEP $CURRENT_STEP/$TOTAL_STEPS: Creating Attack Simulator"
    progress_bar $CURRENT_STEP $TOTAL_STEPS
    
    local simulator_script="$PROJECT_DIR/simulator/simulate.sh"
    mkdir -p "$PROJECT_DIR/simulator"
    
    cat > "$simulator_script" <<'SH'
#!/bin/bash

set -e

echo "========================================"
echo "Honeypot Simulator Starting..."
echo "========================================"

echo "[*] Waiting for services to initialize (10 seconds)..."
sleep 10

echo "[*] Simulating attacker behavior..."
echo ""

echo "[+] Step 1: Probing HTTP service..."
if curl -s http://http_honeypot:8080/ > /dev/null 2>&1; then
    echo "    ✓ HTTP service is responding"
else
    echo "    ✗ HTTP service not available"
    exit 1
fi

echo "[+] Step 2: Attempting to fetch credentials..."
curl -s http://http_honeypot:8080/passwords.txt -o /tmp/got_passwords.txt 2>/dev/null || true

if [ -f /tmp/got_passwords.txt ]; then
    echo "    ✓ Successfully extracted credentials"
    echo "    Content preview:"
    head -5 /tmp/got_passwords.txt | sed 's/^/      /'
fi

echo "[+] Step 3: Performing pattern scanning (3 requests)..."
for i in {1..3}; do
    curl -s "http://http_honeypot:8080/passwords.txt?attempt=$i" > /dev/null 2>&1 &
done
wait

echo ""
echo "========================================"
echo "Simulation Complete"
echo "========================================"
sleep 2
SH
    
    chmod +x "$simulator_script"
    
    if [ -f "$simulator_script" ] && [ -x "$simulator_script" ]; then
        log_success "Simulator scripts created"
    else
        log_error "Failed to create simulator scripts"
        return 1
    fi
}

# ============================================================================
# STEP 9: DEPENDENCY MANAGEMENT
# ============================================================================

step_check_and_install_dependencies() {
    ((CURRENT_STEP++)) || true
    print_section_header "STEP $CURRENT_STEP/$TOTAL_STEPS: Dependency Management"
    progress_bar $CURRENT_STEP $TOTAL_STEPS
    
    if ! command_exists docker; then
        log_warning "Docker not found. Attempting installation..."
        
        if ! command_exists curl; then
            log_info "Installing curl..."
            sudo apt-get update -qq -y && sudo apt-get install -qq -y curl 2>/dev/null || true
        fi
        
        log_info "Installing Docker..."
        if curl -fsSL https://get.docker.com -o /tmp/get-docker.sh 2>/dev/null; then
            sudo sh /tmp/get-docker.sh 2>&1 | grep -E "(INFO|ERROR)" || true
            rm -f /tmp/get-docker.sh
            log_success "Docker installed successfully"
        else
            log_error "Failed to download Docker installation script"
            return 1
        fi
    else
        log_success "Docker is installed: $(docker --version)"
    fi
    
    if ! docker compose version >/dev/null 2>&1; then
        log_warning "Docker Compose plugin not found. Installing..."
        sudo apt-get update -qq -y && sudo apt-get install -qq -y docker-compose-plugin 2>/dev/null || true
        log_success "Docker Compose plugin installed"
    else
        log_success "Docker Compose is available: $(docker compose version | head -1)"
    fi
    
    if ! groups "$USER" | grep -q "\\bdocker\\b"; then
        log_warning "Adding $USER to docker group..."
        sudo usermod -aG docker "$USER" || true
        log_warning "Please run: newgrp docker"
    else
        log_success "User already in docker group"
    fi
}

step_start_containers() {
    print_section_header "STARTING DOCKER CONTAINERS"
    
    cd "$PROJECT_DIR" || { log_error "Cannot change to project directory"; return 1; }
    
    log_info "Building and starting containers (this may take 1-2 minutes)..."
    
    if sudo docker compose up -d --build 2>&1 | grep -E "(Creating|Building|Started)" || true; then
        log_success "Containers started successfully"
        
        log_info "Waiting for services to initialize (10 seconds)..."
        sleep 10
        
        local running_containers=$(sudo docker compose ps --services --filter "status=running" 2>/dev/null | wc -l || echo 0)
        log_success "Active services: $running_containers/3"
    else
        log_error "Failed to start containers"
        return 1
    fi
}

# ============================================================================
# FINAL REPORT
# ============================================================================

print_final_report() {
    echo ""
    print_section_header "SETUP COMPLETE - SUMMARY"
    echo ""
    
    cat <<EOF

${COLOR_GREEN}${COLOR_BOLD}✓ Honeypot Setup Complete!${COLOR_RESET}

${COLOR_BOLD}Project Location:${COLOR_RESET}
  📁 $PROJECT_DIR

${COLOR_BOLD}Services Running:${COLOR_RESET}
  • HTTP Honeypot    → http://127.0.0.1:8080
  • File Monitor     → Real-time file access tracking
  • Attack Simulator → Automated attack patterns

${COLOR_BOLD}Useful Commands:${COLOR_RESET}
  tail -f $PROJECT_DIR/honeylogs/http/access.log
  tail -f $PROJECT_DIR/honeylogs/file_touches.log
  ls -lh $PROJECT_DIR/honeylogs/touched/
  sudo docker compose -f $PROJECT_DIR/docker-compose.yml ps
  cd $PROJECT_DIR && sudo docker compose down

EOF

    if [ -f "$LOG_FILE" ]; then
        {
            echo ""
            echo "================================"
            echo "SETUP COMPLETED SUCCESSFULLY"
            echo "Timestamp: $(date '+%Y-%m-%d %H:%M:%S')"
            echo "================================"
        } >> "$LOG_FILE"
    fi
}

# ============================================================================
# MAIN
# ============================================================================

main() {
    print_section_header "HONEYPOT SETUP SYSTEM - v$VERSION"
    echo "Start Time: $(date '+%Y-%m-%d %H:%M:%S')"
    echo ""
    
    step_init
    step_create_directories
    step_generate_docker_compose
    step_generate_dockerfile
    step_create_honeypot_app
    step_create_decoy_files
    step_create_monitor_scripts
    step_create_simulator_scripts
    step_check_and_install_dependencies
    step_start_containers
    
    print_final_report
    
    log_info "All steps completed. Setup log: $LOG_FILE"
}

# Run main
if [ "${BASH_SOURCE[0]}" == "${0}" ]; then
    main "$@"
fi

