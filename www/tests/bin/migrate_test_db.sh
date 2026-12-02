#!/usr/bin/env bash
#
# Applies the migrations from config/db to the test database with
# the same Flyway service and history tables as the
# development database (flyway_core, flyway_myapp).

set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

load_test_environment
guard_test_database_name
require_running_container "${MYSQL_CONTAINER_NAME}"

cd "${REPO_ROOT}"

case "${1:-}" in
    --from-empty) ;;
    "") ;;
    *) echo "Usage: $0 [--from-empty]" >&2; exit 2 ;;
esac

migrate() {
    local folder="$1"
    shift
    [[ -d "config/db/${folder}" ]] || return 0

    echo "Migrating '${folder}' into '${TEST_MYSQL_DATABASE}'..."

    # FLYWAY_DB_FOLDER selects the mounted migration folder in compose-dev.yml.
    # '--no-deps' matters: without it 'docker compose run' recreates the
    # dependent services and restarts the running dev stack. MSYS_NO_PATHCONV
    # stops Git Bash on Windows from rewriting '/flyway/...' into a Windows path.
    FLYWAY_DB_FOLDER="${folder}" MSYS_NO_PATHCONV=1 \
    test_compose run --rm --no-deps flyway \
        -url="jdbc:mysql://${TEST_MYSQL_HOST}:${TEST_MYSQL_PORT}/${TEST_MYSQL_DATABASE}?useSSL=false&allowPublicKeyRetrieval=true" \
        -locations="filesystem:/flyway/${folder}" \
        -table="flyway_${folder}" \
        -baselineOnMigrate=true \
        "$@" migrate
}

initial_core_target="${TEST_INITIAL_CORE_MIGRATION_TARGET:-}"
if [[ -n "${initial_core_target}" && ! "${initial_core_target}" =~ ^[1-9][0-9]*$ ]]; then
    echo "Aborted: invalid TEST_INITIAL_CORE_MIGRATION_TARGET." >&2
    exit 1
fi

if [[ "${1:-}" == "--from-empty" && -n "${initial_core_target}" ]]; then
    migrate core "-target=${initial_core_target}"
    migrate myapp
    migrate core
else
    migrate core
    migrate myapp
fi

echo "Migrations applied to '${TEST_MYSQL_DATABASE}'."
