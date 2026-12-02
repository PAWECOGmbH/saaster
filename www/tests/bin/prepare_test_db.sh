#!/usr/bin/env bash
#
# Builds the test environment from scratch: configuration, empty database,
# and migrations. An optional project fixture can select an initial core migration target.

set -euo pipefail

TEST_BIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

bash "${TEST_BIN_DIR}/write_test_config.sh"
bash "${TEST_BIN_DIR}/reset_test_db.sh"
bash "${TEST_BIN_DIR}/migrate_test_db.sh" --from-empty

echo "Test environment ready."
