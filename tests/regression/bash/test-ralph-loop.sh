#!/usr/bin/env bash
#
# Regression tests for ralph-loop.sh helper functions.
# Extracts and tests functions in isolation without running the full loop.
#
# Usage:
#   bash tests/regression/bash/test-ralph-loop.sh
#
# Exit codes:
#   0 - All tests passed
#   1 - One or more tests failed

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
FIXTURE_DIR="$SCRIPT_DIR/../fixtures"
SOURCE_SCRIPT="$REPO_ROOT/scripts/bash/ralph-loop.sh"
RUN_COMMAND="$REPO_ROOT/commands/run.md"
ITERATE_GUIDANCE="$REPO_ROOT/commands/iterate.md"

# Test bookkeeping
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0
FAILURES=()

#region Test Harness

assert_eq() {
    local test_name="$1"
    local expected="$2"
    local actual="$3"
    ((TESTS_RUN++))

    if [[ "$expected" == "$actual" ]]; then
        echo -e "  \033[32mPASS\033[0m $test_name"
        ((TESTS_PASSED++))
    else
        echo -e "  \033[31mFAIL\033[0m $test_name"
        printf '         expected: [%s]\n' "$expected"
        printf '         actual:   [%s]\n' "$actual"
        ((TESTS_FAILED++))
        FAILURES+=("$test_name")
    fi
}

assert_true() {
    local test_name="$1"
    shift
    ((TESTS_RUN++))

    if "$@" >/dev/null 2>&1; then
        echo -e "  \033[32mPASS\033[0m $test_name"
        ((TESTS_PASSED++))
    else
        echo -e "  \033[31mFAIL\033[0m $test_name"
        printf '         command returned non-zero: %s\n' "$*"
        ((TESTS_FAILED++))
        FAILURES+=("$test_name")
    fi
}

assert_false() {
    local test_name="$1"
    shift
    ((TESTS_RUN++))

    if "$@" >/dev/null 2>&1; then
        echo -e "  \033[31mFAIL\033[0m $test_name"
        printf '         command should have failed but returned 0: %s\n' "$*"
        ((TESTS_FAILED++))
        FAILURES+=("$test_name")
    else
        echo -e "  \033[32mPASS\033[0m $test_name"
        ((TESTS_PASSED++))
    fi
}

section() {
    echo ""
    echo -e "\033[36m── $1 ──\033[0m"
}

#endregion

#region Extract Functions

# Source only the helper functions from ralph-loop.sh (not the main script body).
# We extract from the Helper Functions region to avoid triggering argument parsing.
extract_functions() {
    # Extract get_incomplete_task_count
    sed -n '/^get_incomplete_task_count()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^get_incomplete_task_ids()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^get_completed_task_ids()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^get_incomplete_task_count_at_commit()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^get_incomplete_task_ids_at_commit()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^get_completed_task_ids_at_commit()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^count_completed_task_ids()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^count_added_unchecked_task_ids()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract initialize_progress_file
    sed -n '/^initialize_progress_file()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract Ralph memory helpers
    sed -n '/^extract_ralph_memory_lines()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^is_valid_utc_timestamp()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^load_ralph_memory_schema()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^validate_ralph_memory_template()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^get_current_handoff_content()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^validate_ralph_memory_file()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^render_ralph_memory()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^prepare_ralph_memory()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract coordinated commit helpers
    sed -n '/^get_git_head_snapshot()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^get_task_state_snapshot()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^get_repo_relative_path()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^validate_iteration_commit_history()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^validate_initial_state_postconditions()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^validate_completion_gate()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract get_agent_cli_kind
    sed -n '/^get_agent_cli_kind()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract Spec Kit integration helpers
    sed -n '/^get_specify_integration_field()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^get_specify_integration_invoke_separator()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^build_integration_command_name()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^is_copilot_skills_mode()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^build_copilot_iteration_prompt()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract build_iteration_prompt
    sed -n '/^build_iteration_prompt()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract invoke_copilot_iteration
    sed -n '/^invoke_copilot_iteration()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract agent resolution failure helper
    sed -n '/^is_agent_resolution_failure()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract invoke_codex_iteration
    sed -n '/^invoke_codex_iteration()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract invoke_claude_iteration
    sed -n '/^invoke_claude_iteration()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^invoke_opencode_iteration()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^invoke_agy_iteration()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^invoke_agent_iteration()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract test_completion_signal
    sed -n '/^test_completion_signal()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract load_ralph_config
    sed -n '/^normalize_config_value()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^load_ralph_config()/,/^}/p' "$SOURCE_SCRIPT"
    # Extract commit policy helpers
    sed -n '/^resolve_commit_policy()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^infer_issue_number()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^build_commit_subject()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^validate_commit_subject()/,/^}/p' "$SOURCE_SCRIPT"
    sed -n '/^is_recoverable_commit_subject_postcondition()/,/^}/p' "$SOURCE_SCRIPT"
}

eval "$(extract_functions)"

#endregion

#region Tests: centralized completion gate

section "centralized completion gate"

completion_helper=$(sed -n '/^validate_completion_gate()/,/^}/p' "$SOURCE_SCRIPT")
assert_false "completion gate has no Git mutation or repair" grep -Eq 'git .*([[:space:]])(commit|add|amend|reset|rebase|revert|checkout|stash)([[:space:]]|$)' <<< "$completion_helper"
initial_gate_line=$(grep -n 'validate_completion_gate "absent"' "$SOURCE_SCRIPT" | head -n 1 | cut -d: -f1)
signal_gate_line=$(grep -n 'validate_completion_gate "$exit_code"' "$SOURCE_SCRIPT" | head -n 1 | cut -d: -f1)
assert_true "initial task-zero uses centralized gate" test -n "$initial_gate_line"
assert_true "post-agent candidates use centralized gate" test -n "$signal_gate_line"

TMP_GATE_ROOT=$(mktemp -d)
TMP_INITIAL_REPO="$TMP_GATE_ROOT/initial"
TMP_INITIAL_SPEC="$TMP_INITIAL_REPO/specs/test-feature"
mkdir -p "$TMP_INITIAL_SPEC"
git -C "$TMP_INITIAL_REPO" init -q
git -C "$TMP_INITIAL_REPO" config user.name "Ralph Test"
git -C "$TMP_INITIAL_REPO" config user.email "ralph@example.test"
cp "$FIXTURE_DIR/tasks-all-done.md" "$TMP_INITIAL_SPEC/tasks.md"
cp "$FIXTURE_DIR/ralph-memory-valid-complete.md" "$TMP_INITIAL_SPEC/ralph-memory.md"
printf '%s\n' '# Ralph Progress Log' > "$TMP_INITIAL_SPEC/progress.md"
printf '%s\n' 'initial' > "$TMP_INITIAL_REPO/source.txt"
git -C "$TMP_INITIAL_REPO" add .
git -C "$TMP_INITIAL_REPO" commit -qm "initial complete state"

NEVER_AGENT="$TMP_GATE_ROOT/copilot"
cat > "$NEVER_AGENT" << 'NEVERAGENT'
#!/usr/bin/env bash
printf '%s\n' invoked >> "$RALPH_TEST_CALLS"
exit 99
NEVERAGENT
chmod +x "$NEVER_AGENT"
INITIAL_CALLS="$TMP_GATE_ROOT/initial.calls"
initial_head=$(git -C "$TMP_INITIAL_REPO" rev-parse HEAD)
set +e
initial_output=$(cd "$TMP_INITIAL_REPO" && RALPH_TEST_CALLS="$INITIAL_CALLS" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_INITIAL_SPEC/tasks.md" --spec-dir "$TMP_INITIAL_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$NEVER_AGENT" 2>&1)
initial_exit=$?
set -e
assert_eq "clean initial task-zero exits success" "0" "$initial_exit"
assert_true "clean initial task-zero reports completion" grep -q '<promise>COMPLETE</promise>' <<< "$initial_output"
assert_false "clean initial task-zero invokes no agent" test -e "$INITIAL_CALLS"
assert_eq "clean initial gate leaves history unchanged" "$initial_head" "$(git -C "$TMP_INITIAL_REPO" rev-parse HEAD)"

# Commits made before this Ralph process are outside its transaction boundary.
# A clean human-authored tasks refinement after completion must not be judged as
# a malformed Ralph work-unit commit.
printf '%s\n' '- [x] T002 Refined requirement after review' >> "$TMP_INITIAL_SPEC/tasks.md"
git -C "$TMP_INITIAL_REPO" add "$TMP_INITIAL_SPEC/tasks.md"
git -C "$TMP_INITIAL_REPO" commit -qm "refine tasks after completed run"
rerun_head=$(git -C "$TMP_INITIAL_REPO" rev-parse HEAD)
set +e
rerun_output=$(cd "$TMP_INITIAL_REPO" && RALPH_TEST_CALLS="$INITIAL_CALLS" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_INITIAL_SPEC/tasks.md" --spec-dir "$TMP_INITIAL_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$NEVER_AGENT" 2>&1)
rerun_exit=$?
set -e
assert_eq "post-completion tasks-only commit permits rerun" "0" "$rerun_exit"
assert_true "post-completion tasks-only rerun reports completion" grep -q '<promise>COMPLETE</promise>' <<< "$rerun_output"
assert_false "post-completion tasks-only rerun reports no historical commit defect" grep -q 'commit-postcondition-invalid:' <<< "$rerun_output"
assert_false "post-completion tasks-only rerun invokes no agent" test -e "$INITIAL_CALLS"
assert_eq "post-completion tasks-only rerun preserves HEAD" "$rerun_head" "$(git -C "$TMP_INITIAL_REPO" rev-parse HEAD)"

TMP_MISSING_PROGRESS_REPO="$TMP_GATE_ROOT/missing-progress"
cp -R "$TMP_INITIAL_REPO" "$TMP_MISSING_PROGRESS_REPO"
TMP_MISSING_PROGRESS_SPEC="$TMP_MISSING_PROGRESS_REPO/specs/test-feature"
git -C "$TMP_MISSING_PROGRESS_REPO" rm -q "$TMP_MISSING_PROGRESS_SPEC/progress.md"
git -C "$TMP_MISSING_PROGRESS_REPO" rm -q "$TMP_MISSING_PROGRESS_SPEC/tasks.md"
git -C "$TMP_MISSING_PROGRESS_REPO" commit -qm "remove progress after completion"
set +e
missing_progress_output=$(cd "$TMP_MISSING_PROGRESS_REPO" && RALPH_TEST_CALLS="$INITIAL_CALLS" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_MISSING_PROGRESS_SPEC/tasks.md" --spec-dir "$TMP_MISSING_PROGRESS_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$NEVER_AGENT" 2>&1)
missing_progress_exit=$?
set -e
assert_eq "missing progress blocks initial completion" "1" "$missing_progress_exit"
assert_true "missing progress reports current-state artifact defect" grep -q '^state-artifact-missing:' <<< "$missing_progress_output"
assert_true "missing tasks reports authoritative task artifact defect" grep -q "required tasks file not found: $TMP_MISSING_PROGRESS_SPEC/tasks.md" <<< "$missing_progress_output"
assert_true "missing progress reports authoritative audit artifact defect" grep -q "required progress file not found: $TMP_MISSING_PROGRESS_SPEC/progress.md" <<< "$missing_progress_output"
assert_true "missing progress reports current-state postcondition defect" grep -q '^state-postcondition-invalid:' <<< "$missing_progress_output"
assert_false "missing progress does not report iteration history defect" grep -q 'commit-postcondition-invalid:' <<< "$missing_progress_output"
assert_false "missing progress completion invokes no agent" test -e "$INITIAL_CALLS"

TMP_IGNORED_STATE_REPO="$TMP_GATE_ROOT/ignored-state"
TMP_IGNORED_STATE_SPEC="$TMP_IGNORED_STATE_REPO/specs/test-feature"
mkdir -p "$TMP_IGNORED_STATE_SPEC"
git -C "$TMP_IGNORED_STATE_REPO" init -q
git -C "$TMP_IGNORED_STATE_REPO" config user.name "Ralph Test"
git -C "$TMP_IGNORED_STATE_REPO" config user.email "ralph@example.test"
cp "$FIXTURE_DIR/tasks-all-done.md" "$TMP_IGNORED_STATE_SPEC/tasks.md"
cp "$FIXTURE_DIR/ralph-memory-valid-complete.md" "$TMP_IGNORED_STATE_SPEC/ralph-memory.md"
printf '%s\n' '# Ralph Progress Log' > "$TMP_IGNORED_STATE_SPEC/progress.md"
printf '%s\n' 'specs/' > "$TMP_IGNORED_STATE_REPO/.gitignore"
printf '%s\n' 'tracked source' > "$TMP_IGNORED_STATE_REPO/source.txt"
git -C "$TMP_IGNORED_STATE_REPO" add .gitignore source.txt
git -C "$TMP_IGNORED_STATE_REPO" commit -qm "ignore untracked feature state"
set +e
ignored_state_output=$(cd "$TMP_IGNORED_STATE_REPO" && RALPH_TEST_CALLS="$INITIAL_CALLS" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_IGNORED_STATE_SPEC/tasks.md" --spec-dir "$TMP_IGNORED_STATE_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$NEVER_AGENT" 2>&1)
ignored_state_exit=$?
set -e
assert_eq "ignored untracked state blocks initial completion" "1" "$ignored_state_exit"
assert_eq "ignored state reports all three untracked artifacts" "3" "$(grep -c '^state-artifact-untracked:' <<< "$ignored_state_output")"
assert_true "ignored state reports tasks artifact" grep -q 'state-artifact-untracked:.*tasks.md' <<< "$ignored_state_output"
assert_true "ignored state reports progress artifact" grep -q 'state-artifact-untracked:.*progress.md' <<< "$ignored_state_output"
assert_true "ignored state reports memory artifact" grep -q 'state-artifact-untracked:.*ralph-memory.md' <<< "$ignored_state_output"
assert_false "ignored untracked state invokes no agent" test -e "$INITIAL_CALLS"

printf '%s\n' 'dirty tracked' >> "$TMP_INITIAL_REPO/source.txt"
printf '%s\n' 'dirty untracked' > "$TMP_INITIAL_REPO/dirty-two.txt"
dirty_head=$(git -C "$TMP_INITIAL_REPO" rev-parse HEAD)
set +e
dirty_output=$(cd "$TMP_INITIAL_REPO" && RALPH_TEST_CALLS="$INITIAL_CALLS" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_INITIAL_SPEC/tasks.md" --spec-dir "$TMP_INITIAL_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$NEVER_AGENT" 2>&1)
dirty_exit=$?
set -e
assert_eq "dirty initial task-zero exits one" "1" "$dirty_exit"
assert_true "dirty gate reports tracked porcelain" grep -Fq 'dirty-path:  M source.txt' <<< "$dirty_output"
assert_true "dirty gate reports untracked porcelain" grep -Fq 'dirty-path: ?? dirty-two.txt' <<< "$dirty_output"
assert_false "dirty initial task-zero invokes no agent" test -e "$INITIAL_CALLS"
assert_eq "dirty completion reporting leaves history unchanged" "$dirty_head" "$(git -C "$TMP_INITIAL_REPO" rev-parse HEAD)"
printf '%s\n' 'initial' > "$TMP_INITIAL_REPO/source.txt"
rm -f "$TMP_INITIAL_REPO/dirty-two.txt"

cp "$FIXTURE_DIR/ralph-memory-valid-active.md" "$TMP_INITIAL_SPEC/ralph-memory.md"
git -C "$TMP_INITIAL_REPO" add "$TMP_INITIAL_SPEC/ralph-memory.md"
git -C "$TMP_INITIAL_REPO" commit -qm "stale handoff fixture"
stale_head=$(git -C "$TMP_INITIAL_REPO" rev-parse HEAD)
set +e
stale_output=$(cd "$TMP_INITIAL_REPO" && RALPH_TEST_CALLS="$INITIAL_CALLS" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_INITIAL_SPEC/tasks.md" --spec-dir "$TMP_INITIAL_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$NEVER_AGENT" 2>&1)
stale_exit=$?
set -e
assert_eq "nonterminal handoff blocks initial completion" "1" "$stale_exit"
assert_true "nonterminal handoff reports handoff-invalid" grep -q '^handoff-invalid:' <<< "$stale_output"
assert_false "stale handoff starts no reconciliation agent" test -e "$INITIAL_CALLS"
assert_eq "stale handoff leaves history unchanged" "$stale_head" "$(git -C "$TMP_INITIAL_REPO" rev-parse HEAD)"

cp "$FIXTURE_DIR/ralph-memory-valid-complete.md" "$TMP_INITIAL_SPEC/ralph-memory.md"
printf '%s\n' '- extra completion content' >> "$TMP_INITIAL_SPEC/ralph-memory.md"
git -C "$TMP_INITIAL_REPO" add "$TMP_INITIAL_SPEC/ralph-memory.md"
git -C "$TMP_INITIAL_REPO" commit -qm "invalid handoff shape fixture"
set +e
shape_output=$(cd "$TMP_INITIAL_REPO" && RALPH_TEST_CALLS="$INITIAL_CALLS" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_INITIAL_SPEC/tasks.md" --spec-dir "$TMP_INITIAL_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$NEVER_AGENT" 2>&1)
shape_exit=$?
set -e
assert_eq "extra handoff content blocks completion" "1" "$shape_exit"
assert_true "extra handoff content reports handoff-invalid" grep -q '^handoff-invalid:' <<< "$shape_output"

TMP_ACTIVE_REPO="$TMP_GATE_ROOT/active"
TMP_ACTIVE_SPEC="$TMP_ACTIVE_REPO/specs/test-feature"
mkdir -p "$TMP_ACTIVE_SPEC"
git -C "$TMP_ACTIVE_REPO" init -q
git -C "$TMP_ACTIVE_REPO" config user.name "Ralph Test"
git -C "$TMP_ACTIVE_REPO" config user.email "ralph@example.test"
printf '%s\n' '- [ ] T001 Complete work' > "$TMP_ACTIVE_SPEC/tasks.md"
cp "$FIXTURE_DIR/ralph-memory-valid-active.md" "$TMP_ACTIVE_SPEC/ralph-memory.md"
printf '%s\n' '# Ralph Progress Log' > "$TMP_ACTIVE_SPEC/progress.md"
printf '%s\n' 'initial' > "$TMP_ACTIVE_REPO/source.txt"
git -C "$TMP_ACTIVE_REPO" add .
git -C "$TMP_ACTIVE_REPO" commit -qm "active state"

# Model a completed run followed by a human-authored tasks-only commit that
# introduces revised work. That commit is the next run's trusted boundary.
printf '%s\n' '- [x] T001 Complete work' > "$TMP_ACTIVE_SPEC/tasks.md"
cp "$FIXTURE_DIR/ralph-memory-valid-complete.md" "$TMP_ACTIVE_SPEC/ralph-memory.md"
printf '%s\n' 'completed prior run' >> "$TMP_ACTIVE_SPEC/progress.md"
printf '%s\n' 'completed prior implementation' >> "$TMP_ACTIVE_REPO/source.txt"
git -C "$TMP_ACTIVE_REPO" add .
git -C "$TMP_ACTIVE_REPO" commit -qm "complete prior Ralph run"
printf '%s\n' '- [ ] T001 Complete work' > "$TMP_ACTIVE_SPEC/tasks.md"
git -C "$TMP_ACTIVE_REPO" add "$TMP_ACTIVE_SPEC/tasks.md"
git -C "$TMP_ACTIVE_REPO" commit -qm "refine tasks after completed run"

mkdir -p "$TMP_GATE_ROOT/active-agent"
ACTIVE_AGENT="$TMP_GATE_ROOT/active-agent/copilot"
cat > "$ACTIVE_AGENT" << 'ACTIVEAGENT'
#!/usr/bin/env bash
printf '%s\n' invoked >> "$RALPH_TEST_CALLS"
case "$RALPH_TEST_MODE" in
    failed-token)
        printf '%s\n' '<promise>COMPLETE</promise>'
        exit 7
        ;;
    remaining-token)
        printf '%s\n' '<promise>COMPLETE</promise>'
        exit 0
        ;;
    complete|complete-dirty)
        sed -i.bak 's/- \[ \] T001/- [x] T001/' "$RALPH_TEST_SPEC/tasks.md"
        rm -f "$RALPH_TEST_SPEC/tasks.md.bak"
        cp "$RALPH_TEST_COMPLETE_MEMORY" "$RALPH_TEST_SPEC/ralph-memory.md"
        sed -i.bak 's/- Keep Bash and PowerShell behavior equivalent\./- Completed revised work with cross-platform parity./' "$RALPH_TEST_SPEC/ralph-memory.md"
        rm -f "$RALPH_TEST_SPEC/ralph-memory.md.bak"
        printf '%s\n' 'completed iteration' >> "$RALPH_TEST_SPEC/progress.md"
        printf '%s\n' 'substantive completion' >> source.txt
        git add source.txt "$RALPH_TEST_SPEC/tasks.md" "$RALPH_TEST_SPEC/ralph-memory.md" "$RALPH_TEST_SPEC/progress.md"
        git commit -qm "complete work unit"
        if [[ "$RALPH_TEST_MODE" == "complete-dirty" ]]; then
            printf '%s\n' one > dirty-one.txt
            printf '%s\n' two > dirty-two.txt
        fi
        printf '%s\n' '<promise>COMPLETE</promise>'
        exit 0
        ;;
    expansion)
        sed -i.bak 's/- \[ \] T001/- [x] T001/' "$RALPH_TEST_SPEC/tasks.md"
        rm -f "$RALPH_TEST_SPEC/tasks.md.bak"
        printf '%s\n' '- [ ] T002 Follow-up slice' '- [ ] T003 Follow-up slice' >> "$RALPH_TEST_SPEC/tasks.md"
        printf '%s\n' '- task expansion handoff' >> "$RALPH_TEST_SPEC/ralph-memory.md"
        printf '%s\n' 'expanded task list' >> "$RALPH_TEST_SPEC/progress.md"
        printf '%s\n' 'substantive expansion' >> source.txt
        git add source.txt "$RALPH_TEST_SPEC/tasks.md" "$RALPH_TEST_SPEC/ralph-memory.md" "$RALPH_TEST_SPEC/progress.md"
        git commit -qm "expand task list"
        exit 0
        ;;
    subject-bad-then-repair)
        call_count=$(wc -l < "$RALPH_TEST_CALLS" | tr -d ' ')
        if [[ "$call_count" -eq 1 ]]; then
            sed -i.bak 's/- \[ \] T001/- [x] T001/' "$RALPH_TEST_SPEC/tasks.md"
            rm -f "$RALPH_TEST_SPEC/tasks.md.bak"
            cp "$RALPH_TEST_COMPLETE_MEMORY" "$RALPH_TEST_SPEC/ralph-memory.md"
            printf '%s\n' 'completed iteration with bad subject' >> "$RALPH_TEST_SPEC/progress.md"
            printf '%s\n' 'substantive subject validation work' >> source.txt
            git add source.txt "$RALPH_TEST_SPEC/tasks.md" "$RALPH_TEST_SPEC/ralph-memory.md" "$RALPH_TEST_SPEC/progress.md"
            git commit -qm "fix(other): US1 Phase 6 Complete work"
        else
            git commit --amend -qm "feat(myteam): complete reviewed work #69"
        fi
        printf '%s\n' '<promise>COMPLETE</promise>'
        exit 0
        ;;
    subject-no-prefix-issue-then-repair)
        call_count=$(wc -l < "$RALPH_TEST_CALLS" | tr -d ' ')
        if [[ "$call_count" -eq 1 ]]; then
            sed -i.bak 's/- \[ \] T001/- [x] T001/' "$RALPH_TEST_SPEC/tasks.md"
            rm -f "$RALPH_TEST_SPEC/tasks.md.bak"
            cp "$RALPH_TEST_COMPLETE_MEMORY" "$RALPH_TEST_SPEC/ralph-memory.md"
            printf '%s\n' 'completed iteration with incorrect issue suffix' >> "$RALPH_TEST_SPEC/progress.md"
            printf '%s\n' 'substantive issue suffix validation work' >> source.txt
            git add source.txt "$RALPH_TEST_SPEC/tasks.md" "$RALPH_TEST_SPEC/ralph-memory.md" "$RALPH_TEST_SPEC/progress.md"
            git commit -qm "feat(myteam): complete work #999"
        else
            git commit --amend -qm "feat(myteam): complete work"
        fi
        printf '%s\n' '<promise>COMPLETE</promise>'
        exit 0
        ;;
esac
ACTIVEAGENT
chmod +x "$ACTIVE_AGENT"

ACTIVE_CALLS="$TMP_GATE_ROOT/active.calls"
set +e
failed_token_output=$(cd "$TMP_ACTIVE_REPO" && RALPH_TEST_CALLS="$ACTIVE_CALLS" RALPH_TEST_MODE=failed-token RALPH_TEST_SPEC="$TMP_ACTIVE_SPEC" RALPH_TEST_COMPLETE_MEMORY="$FIXTURE_DIR/ralph-memory-valid-complete.md" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_ACTIVE_SPEC/tasks.md" --spec-dir "$TMP_ACTIVE_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$ACTIVE_AGENT" 2>&1)
failed_token_exit=$?
set -e
assert_eq "failed agent completion token exits one" "1" "$failed_token_exit"
assert_true "failed token reports agent result" grep -q '^agent-result-invalid:' <<< "$failed_token_output"
assert_eq "failed token starts no next iteration" "1" "$(wc -l < "$ACTIVE_CALLS" | tr -d ' ')"

rm -f "$ACTIVE_CALLS"
set +e
remaining_token_output=$(cd "$TMP_ACTIVE_REPO" && RALPH_TEST_CALLS="$ACTIVE_CALLS" RALPH_TEST_MODE=remaining-token RALPH_TEST_SPEC="$TMP_ACTIVE_SPEC" RALPH_TEST_COMPLETE_MEMORY="$FIXTURE_DIR/ralph-memory-valid-complete.md" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_ACTIVE_SPEC/tasks.md" --spec-dir "$TMP_ACTIVE_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$ACTIVE_AGENT" 2>&1)
remaining_token_exit=$?
set -e
assert_eq "completion token with remaining task exits one" "1" "$remaining_token_exit"
assert_true "remaining-task token reports task count" grep -q '^tasks-incomplete: 1' <<< "$remaining_token_output"
assert_eq "remaining-task token starts no next iteration" "1" "$(wc -l < "$ACTIVE_CALLS" | tr -d ' ')"

TMP_EXPANSION_REPO="$TMP_GATE_ROOT/task-expansion"
cp -R "$TMP_ACTIVE_REPO" "$TMP_EXPANSION_REPO"
TMP_EXPANSION_SPEC="$TMP_EXPANSION_REPO/specs/test-feature"
rm -f "$ACTIVE_CALLS"
set +e
expansion_output=$(cd "$TMP_EXPANSION_REPO" && RALPH_TEST_CALLS="$ACTIVE_CALLS" RALPH_TEST_MODE=expansion RALPH_TEST_SPEC="$TMP_EXPANSION_SPEC" RALPH_TEST_COMPLETE_MEMORY="$FIXTURE_DIR/ralph-memory-valid-complete.md" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_EXPANSION_SPEC/tasks.md" --spec-dir "$TMP_EXPANSION_SPEC" --max-iterations 1 --model "fake-model" --agent-cli "$ACTIVE_AGENT" 2>&1)
expansion_exit=$?
set -e
assert_eq "task expansion reaches iteration limit with remaining work" "1" "$expansion_exit"
assert_true "task expansion reports accepted added tasks" grep -q 'Task expansion accepted: 2 new unchecked task(s) added' <<< "$expansion_output"
assert_true "task expansion summary counts completed existing task" grep -q 'Tasks completed: 1' <<< "$expansion_output"
assert_true "task expansion summary reports new remaining tasks" grep -q 'Tasks remaining: 2' <<< "$expansion_output"

rm -f "$ACTIVE_CALLS"
set +e
post_output=$(cd "$TMP_ACTIVE_REPO" && RALPH_TEST_CALLS="$ACTIVE_CALLS" RALPH_TEST_MODE=complete RALPH_TEST_SPEC="$TMP_ACTIVE_SPEC" RALPH_TEST_COMPLETE_MEMORY="$FIXTURE_DIR/ralph-memory-valid-complete.md" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_ACTIVE_SPEC/tasks.md" --spec-dir "$TMP_ACTIVE_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$ACTIVE_AGENT" 2>&1)
post_exit=$?
set -e
assert_eq "clean post-agent completion exits success" "0" "$post_exit"
assert_true "clean post-agent completion reports promise" grep -q '<promise>COMPLETE</promise>' <<< "$post_output"
assert_eq "clean post-agent completion invokes once" "1" "$(wc -l < "$ACTIVE_CALLS" | tr -d ' ')"
assert_false "resumed work ignores pre-run tasks-only commit shape" grep -q 'coordinated-commit-invalid:' <<< "$post_output"

TMP_SUBJECT_REPO="$TMP_GATE_ROOT/subject-repair"
cp -R "$TMP_ACTIVE_REPO" "$TMP_SUBJECT_REPO"
TMP_SUBJECT_SPEC="$TMP_SUBJECT_REPO/specs/test-feature"
mkdir -p "$TMP_SUBJECT_REPO/.specify/extensions/ralph"
cat > "$TMP_SUBJECT_REPO/.specify/extensions/ralph/ralph-config.yml" << 'SUBJECTCONFIG'
model: "gpt-4o"
max_iterations: 5
agent_cli: "copilot"
commit:
  style: "conventional"
  scope: "myteam"
  issue: "auto"
SUBJECTCONFIG
printf '%s\n' '- [ ] T001 Complete work' > "$TMP_SUBJECT_SPEC/tasks.md"
cp "$FIXTURE_DIR/ralph-memory-valid-active.md" "$TMP_SUBJECT_SPEC/ralph-memory.md"
printf '%s\n' 'active subject validation run' >> "$TMP_SUBJECT_SPEC/progress.md"
git -C "$TMP_SUBJECT_REPO" add .
git -C "$TMP_SUBJECT_REPO" commit -qm "test: active subject validation baseline"
git -C "$TMP_SUBJECT_REPO" checkout -qb 069-feature

SUBJECT_CALLS="$TMP_GATE_ROOT/subject.calls"
set +e
subject_output=$(cd "$TMP_SUBJECT_REPO" && RALPH_TEST_CALLS="$SUBJECT_CALLS" RALPH_TEST_MODE=subject-bad-then-repair RALPH_TEST_SPEC="$TMP_SUBJECT_SPEC" RALPH_TEST_COMPLETE_MEMORY="$FIXTURE_DIR/ralph-memory-valid-complete.md" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_SUBJECT_SPEC/tasks.md" --spec-dir "$TMP_SUBJECT_SPEC" --max-iterations 2 --model "fake-model" --agent-cli "$ACTIVE_AGENT" 2>&1)
subject_exit=$?
set -e
assert_eq "bad commit subject is repairable by next iteration" "0" "$subject_exit"
assert_true "bad commit subject reports commit-subject-invalid" grep -q '^commit-subject-invalid:' <<< "$subject_output"
assert_eq "bad commit subject invokes repair iteration" "2" "$(wc -l < "$SUBJECT_CALLS" | tr -d ' ')"
assert_eq "bad commit subject is amended to policy-compliant subject" "feat(myteam): complete reviewed work #69" "$(git -C "$TMP_SUBJECT_REPO" log -1 --format=%s)"
assert_false "subject repair does not report history rewrite defect" grep -q 'coordinated-commit-invalid: new history cannot be inspected' <<< "$subject_output"
rm -rf "$TMP_SUBJECT_REPO"

TMP_NO_PREFIX_REPO="$TMP_GATE_ROOT/no-prefix-issue-repair"
cp -R "$TMP_ACTIVE_REPO" "$TMP_NO_PREFIX_REPO"
TMP_NO_PREFIX_SPEC="$TMP_NO_PREFIX_REPO/specs/test-feature"
mkdir -p "$TMP_NO_PREFIX_REPO/.specify/extensions/ralph"
cat > "$TMP_NO_PREFIX_REPO/.specify/extensions/ralph/ralph-config.yml" << 'NOPREFIXCONFIG'
model: "gpt-4o"
max_iterations: 5
agent_cli: "copilot"
commit:
  style: "conventional"
  scope: "myteam"
  issue: "auto"
NOPREFIXCONFIG
printf '%s\n' '- [ ] T001 Complete work' > "$TMP_NO_PREFIX_SPEC/tasks.md"
cp "$FIXTURE_DIR/ralph-memory-valid-active.md" "$TMP_NO_PREFIX_SPEC/ralph-memory.md"
printf '%s\n' 'active no-prefix issue validation run' >> "$TMP_NO_PREFIX_SPEC/progress.md"
git -C "$TMP_NO_PREFIX_REPO" add .
git -C "$TMP_NO_PREFIX_REPO" commit -qm "test: active no-prefix issue baseline"

NO_PREFIX_CALLS="$TMP_GATE_ROOT/no-prefix.calls"
set +e
no_prefix_output=$(cd "$TMP_NO_PREFIX_REPO" && RALPH_TEST_CALLS="$NO_PREFIX_CALLS" RALPH_TEST_MODE=subject-no-prefix-issue-then-repair RALPH_TEST_SPEC="$TMP_NO_PREFIX_SPEC" RALPH_TEST_COMPLETE_MEMORY="$FIXTURE_DIR/ralph-memory-valid-complete.md" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_NO_PREFIX_SPEC/tasks.md" --spec-dir "$TMP_NO_PREFIX_SPEC" --max-iterations 2 --model "fake-model" --agent-cli "$ACTIVE_AGENT" 2>&1)
no_prefix_exit=$?
set -e
assert_eq "no-prefix issue suffix is repairable by next iteration" "0" "$no_prefix_exit"
assert_true "no-prefix issue suffix reports commit-subject-invalid" grep -q '^commit-subject-invalid:' <<< "$no_prefix_output"
assert_eq "no-prefix issue suffix invokes repair iteration" "2" "$(wc -l < "$NO_PREFIX_CALLS" | tr -d ' ')"
assert_eq "no-prefix issue suffix is amended away" "feat(myteam): complete work" "$(git -C "$TMP_NO_PREFIX_REPO" log -1 --format=%s)"
rm -rf "$TMP_NO_PREFIX_REPO"

TMP_POST_DIRTY_REPO="$TMP_GATE_ROOT/post-dirty"
cp -R "$TMP_ACTIVE_REPO" "$TMP_POST_DIRTY_REPO"
TMP_POST_DIRTY_SPEC="$TMP_POST_DIRTY_REPO/specs/test-feature"
# Restore an active baseline in the copied repository with a new coordinated commit.
printf '%s\n' '- [ ] T001 Complete work' > "$TMP_POST_DIRTY_SPEC/tasks.md"
cp "$FIXTURE_DIR/ralph-memory-valid-active.md" "$TMP_POST_DIRTY_SPEC/ralph-memory.md"
printf '%s\n' 'active again' >> "$TMP_POST_DIRTY_SPEC/progress.md"
printf '%s\n' 'active baseline' >> "$TMP_POST_DIRTY_REPO/source.txt"
git -C "$TMP_POST_DIRTY_REPO" add .
git -C "$TMP_POST_DIRTY_REPO" commit -qm "active baseline for dirty completion"
post_dirty_baseline_head=$(git -C "$TMP_POST_DIRTY_REPO" rev-parse HEAD)
POST_DIRTY_CALLS="$TMP_GATE_ROOT/post-dirty.calls"
set +e
post_dirty_output=$(cd "$TMP_POST_DIRTY_REPO" && RALPH_TEST_CALLS="$POST_DIRTY_CALLS" RALPH_TEST_MODE=complete-dirty RALPH_TEST_SPEC="$TMP_POST_DIRTY_SPEC" RALPH_TEST_COMPLETE_MEMORY="$FIXTURE_DIR/ralph-memory-valid-complete.md" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_POST_DIRTY_SPEC/tasks.md" --spec-dir "$TMP_POST_DIRTY_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$ACTIVE_AGENT" 2>&1)
post_dirty_exit=$?
set -e
post_dirty_head=$(git -C "$TMP_POST_DIRTY_REPO" rev-parse HEAD)
assert_eq "dirty post-agent completion exits one" "1" "$post_dirty_exit"
assert_true "dirty post-agent gate reports first path" grep -Fq 'dirty-path: ?? dirty-one.txt' <<< "$post_dirty_output"
assert_true "dirty post-agent gate reports second path" grep -Fq 'dirty-path: ?? dirty-two.txt' <<< "$post_dirty_output"
assert_eq "dirty post-agent starts no next iteration" "1" "$(wc -l < "$POST_DIRTY_CALLS" | tr -d ' ')"
assert_eq "dirty post-agent creates only its work-unit commit" "1" "$(git -C "$TMP_POST_DIRTY_REPO" rev-list --count "$post_dirty_baseline_head..$post_dirty_head")"
assert_eq "dirty post-agent reporting adds no repair history" "$post_dirty_head" "$(git -C "$TMP_POST_DIRTY_REPO" rev-parse HEAD)"

cp "$FIXTURE_DIR/ralph-memory-malformed.md" "$TMP_GATE_ROOT/malformed-completion.md"
set +e
aggregate_handoff_output=$(validate_ralph_memory_file "$REPO_ROOT/templates/ralph-memory.md" "$TMP_GATE_ROOT/malformed-completion.md" "test-feature" true 2>&1)
aggregate_handoff_exit=$?
set -e
assert_eq "completion memory aggregate exits one" "1" "$aggregate_handoff_exit"
assert_true "completion memory aggregate includes structural defect" grep -q '^title-invalid:' <<< "$aggregate_handoff_output"
assert_true "completion memory aggregate includes handoff-invalid" grep -q '^handoff-invalid:' <<< "$aggregate_handoff_output"

expected_completion_categories="agent-result-invalid
dirty-path
handoff-invalid
state-artifact-missing
state-artifact-untracked
state-postcondition-invalid
tasks-incomplete"
completion_parity_output="$dirty_output
$shape_output
$missing_progress_output
$ignored_state_output
$failed_token_output
$remaining_token_output
$post_dirty_output
$stale_output"
actual_completion_categories=$(sed -n -E 's/^(agent-result-invalid|dirty-path|handoff-invalid|state-artifact-missing|state-artifact-untracked|state-postcondition-invalid|tasks-incomplete):.*/\1/p' <<< "$completion_parity_output" | LC_ALL=C sort -u)
assert_eq "completion parity exposes the canonical diagnostic categories" "$expected_completion_categories" "$actual_completion_categories"

rm -rf "$TMP_GATE_ROOT"

#endregion

#region Tests: coordinated iteration commits

section "coordinated iteration commits"

persist_line=$(grep -n 'Persist the iteration outcome before any commit' "$ITERATE_GUIDANCE" | head -n 1 | cut -d: -f1)
stage_line=$(grep -n 'Stage substantive files together' "$ITERATE_GUIDANCE" | head -n 1 | cut -d: -f1)
commit_line=$(grep -n 'Create one substantive commit only after coordinated persistence' "$ITERATE_GUIDANCE" | head -n 1 | cut -d: -f1)
assert_true "guidance persists state before staging" test -n "$persist_line" -a "$persist_line" -lt "$stage_line"
assert_true "guidance stages coordinated state before commit" test -n "$stage_line" -a "$stage_line" -lt "$commit_line"

snapshot_line=$(grep -n 'iteration_head_before=$(get_git_head_snapshot' "$SOURCE_SCRIPT" | head -n 1 | cut -d: -f1)
invoke_line=$(grep -n 'output=$(invoke_agent_iteration' "$SOURCE_SCRIPT" | head -n 1 | cut -d: -f1)
validation_line=$(grep -n 'validate_iteration_commit_history' "$SOURCE_SCRIPT" | tail -n 1 | cut -d: -f1)
assert_true "snapshots HEAD before agent invocation" test -n "$snapshot_line" -a "$snapshot_line" -lt "$invoke_line"
assert_true "validates commit history after agent invocation" test -n "$validation_line" -a "$validation_line" -gt "$invoke_line"
history_helper=$(sed -n '/^validate_iteration_commit_history()/,/^}/p' "$SOURCE_SCRIPT")
assert_false "commit validator has no repair or commit mutation" grep -Eq 'git .*([[:space:]])(commit|add|amend|reset|rebase|revert|checkout|stash)([[:space:]]|$)' <<< "$history_helper"

TMP_COMMIT_REPO=$(mktemp -d)
git -C "$TMP_COMMIT_REPO" init -q
git -C "$TMP_COMMIT_REPO" config user.name "Ralph Test"
git -C "$TMP_COMMIT_REPO" config user.email "ralph@example.test"
TMP_COMMIT_SPEC="$TMP_COMMIT_REPO/specs/test-feature"
mkdir -p "$TMP_COMMIT_SPEC"
printf '%s\n' '- [ ] T001 First work' '- [ ] T002 Second work' '- [ ] T003 Review-only work' > "$TMP_COMMIT_SPEC/tasks.md"
cp "$FIXTURE_DIR/ralph-memory-valid-active.md" "$TMP_COMMIT_SPEC/ralph-memory.md"
printf '%s\n' '# Ralph Progress Log' > "$TMP_COMMIT_SPEC/progress.md"
printf '%s\n' 'initial' > "$TMP_COMMIT_REPO/source.txt"
git -C "$TMP_COMMIT_REPO" add .
git -C "$TMP_COMMIT_REPO" commit -qm "initial"

before_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
before_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
before_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
before_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
before_count=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
printf '%s\n' 'substantive one' >> "$TMP_COMMIT_REPO/source.txt"
sed -i.bak 's/- \[ \] T001/- [x] T001/' "$TMP_COMMIT_SPEC/tasks.md"
rm -f "$TMP_COMMIT_SPEC/tasks.md.bak"
printf '%s\n' '- durable learning' >> "$TMP_COMMIT_SPEC/ralph-memory.md"
printf '%s\n' 'iteration one' >> "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" add .
git -C "$TMP_COMMIT_REPO" commit -qm "coordinated work"
after_count=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
assert_true "accepts substantive commit containing all state artifacts" validate_iteration_commit_history "$TMP_COMMIT_REPO" "$before_head" "$before_state" "$before_ids" "$before_completed_ids" 0 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md"

# A failed attempt may retain memory and audit changes, but must leave tasks and
# HEAD untouched so the next substantive transaction can include the records.
failed_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
failed_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
failed_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
failed_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
failed_count=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
printf '%s\n' '- failed approach retained' >> "$TMP_COMMIT_SPEC/ralph-memory.md"
printf '%s\n' 'failed iteration retained' >> "$TMP_COMMIT_SPEC/progress.md"
assert_true "accepts failed-attempt retention without HEAD advance" validate_iteration_commit_history "$TMP_COMMIT_REPO" "$failed_head" "$failed_state" "$failed_ids" "$failed_completed_ids" 7 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md"
assert_eq "failed attempt leaves HEAD unchanged" "$failed_head" "$(get_git_head_snapshot "$TMP_COMMIT_REPO")"
assert_true "failed attempt retains memory change" grep -q 'failed approach retained' "$TMP_COMMIT_SPEC/ralph-memory.md"
assert_true "failed attempt retains audit change" grep -q 'failed iteration retained' "$TMP_COMMIT_SPEC/progress.md"

followup_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
followup_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
followup_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
followup_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
followup_before=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
printf '%s\n' 'substantive two' >> "$TMP_COMMIT_REPO/source.txt"
sed -i.bak 's/- \[ \] T002/- [x] T002/' "$TMP_COMMIT_SPEC/tasks.md"
rm -f "$TMP_COMMIT_SPEC/tasks.md.bak"
git -C "$TMP_COMMIT_REPO" add .
git -C "$TMP_COMMIT_REPO" commit -qm "follow-up coordinated work"
followup_after=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
assert_true "accepts later substantive inclusion of retained records" validate_iteration_commit_history "$TMP_COMMIT_REPO" "$followup_head" "$followup_state" "$followup_ids" "$followup_completed_ids" 0 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md"
followup_paths=$(git -C "$TMP_COMMIT_REPO" show --pretty=format: --name-only HEAD)
assert_true "follow-up commit contains retained memory" grep -Fxq 'specs/test-feature/ralph-memory.md' <<< "$followup_paths"
assert_true "follow-up commit contains retained audit" grep -Fxq 'specs/test-feature/progress.md' <<< "$followup_paths"

# Completing a review-only task may intentionally produce only coordinated
# state. Task advancement distinguishes that work unit from stale bookkeeping.
review_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
review_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
review_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
review_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
review_before=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
sed -i.bak 's/- \[ \] T003/- [x] T003/' "$TMP_COMMIT_SPEC/tasks.md"
rm -f "$TMP_COMMIT_SPEC/tasks.md.bak"
printf '%s\n' '- review completed without a separate artifact' >> "$TMP_COMMIT_SPEC/ralph-memory.md"
printf '%s\n' 'review-only work unit completed' >> "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/ralph-memory.md" "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" commit -qm "review-only coordinated work"
review_after=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
assert_true "accepts coordinated state-only commit when task state advances" validate_iteration_commit_history "$TMP_COMMIT_REPO" "$review_head" "$review_state" "$review_ids" "$review_completed_ids" 0 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md"

# Completing existing tasks while adding follow-up tasks is valid progress even
# when the net number of unchecked tasks increases.
printf '%s\n' '- [ ] T004 Expand implementation slices' '- [ ] T005 Capture coverage gaps' >> "$TMP_COMMIT_SPEC/tasks.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md"
git -C "$TMP_COMMIT_REPO" commit -qm "prepare task expansion"
expansion_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
expansion_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
expansion_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
expansion_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
expansion_before=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
printf '%s\n' 'substantive expansion inventory' >> "$TMP_COMMIT_REPO/source.txt"
sed -i.bak 's/- \[ \] T004/- [x] T004/' "$TMP_COMMIT_SPEC/tasks.md"
sed -i.bak 's/- \[ \] T005/- [x] T005/' "$TMP_COMMIT_SPEC/tasks.md"
rm -f "$TMP_COMMIT_SPEC/tasks.md.bak"
printf '%s\n' '- [ ] T006 Follow-up slice one' '- [ ] T007 Follow-up slice two' '- [ ] T008 Follow-up slice three' >> "$TMP_COMMIT_SPEC/tasks.md"
printf '%s\n' '- task expansion accepted' >> "$TMP_COMMIT_SPEC/ralph-memory.md"
printf '%s\n' 'task expansion completed with follow-up slices' >> "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" add .
git -C "$TMP_COMMIT_REPO" commit -qm "task expansion coordinated work"
expansion_after=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
assert_true "accepts task expansion when existing tasks complete despite increased unchecked count" test "$expansion_after" -gt "$expansion_before"
assert_true "accepts substantive task-expansion commit" validate_iteration_commit_history "$TMP_COMMIT_REPO" "$expansion_head" "$expansion_state" "$expansion_ids" "$expansion_completed_ids" 0 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md"

# A planning/review task whose intended artifact is follow-up tasks may be
# state-only, but it is still valid only when an existing task is checked off.
printf '%s\n' '- [ ] T009 Plan state-only follow-ups' >> "$TMP_COMMIT_SPEC/tasks.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md"
git -C "$TMP_COMMIT_REPO" commit -qm "prepare state-only expansion"
state_expansion_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
state_expansion_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
state_expansion_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
state_expansion_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
state_expansion_before=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
sed -i.bak 's/- \[ \] T009/- [x] T009/' "$TMP_COMMIT_SPEC/tasks.md"
rm -f "$TMP_COMMIT_SPEC/tasks.md.bak"
printf '%s\n' '- [ ] T010 Planned follow-up one' '- [ ] T011 Planned follow-up two' >> "$TMP_COMMIT_SPEC/tasks.md"
printf '%s\n' '- state-only expansion accepted' >> "$TMP_COMMIT_SPEC/ralph-memory.md"
printf '%s\n' 'state-only task expansion completed' >> "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/ralph-memory.md" "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" commit -qm "state-only task expansion"
state_expansion_after=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
assert_true "accepts state-only task expansion when an existing task completes" validate_iteration_commit_history "$TMP_COMMIT_REPO" "$state_expansion_head" "$state_expansion_state" "$state_expansion_ids" "$state_expansion_completed_ids" 0 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md"

# Without task advancement, the same state-only shape is stale bookkeeping.
bookkeeping_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
bookkeeping_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
bookkeeping_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
bookkeeping_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
bookkeeping_count=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
printf '%s\n' 'bookkeeping only' >> "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" commit -qm "bookkeeping only"
bookkeeping_committed_head=$(git -C "$TMP_COMMIT_REPO" rev-parse HEAD)
set +e
bookkeeping_output=$(validate_iteration_commit_history "$TMP_COMMIT_REPO" "$bookkeeping_head" "$bookkeeping_state" "$bookkeeping_ids" "$bookkeeping_completed_ids" 0 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md" 2>&1)
bookkeeping_exit=$?
set -e
assert_eq "bookkeeping-only commit validation exits one" "1" "$bookkeeping_exit"
assert_true "reports bookkeeping-only violation" grep -q '^bookkeeping-only:' <<< "$bookkeeping_output"
assert_eq "bookkeeping reporting does not mutate HEAD" "$bookkeeping_committed_head" "$(get_git_head_snapshot "$TMP_COMMIT_REPO")"

# Adding tasks without checking off existing work remains invalid task churn.
task_add_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
task_add_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
task_add_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
task_add_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
task_add_count=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
printf '%s\n' '- [ ] T012 Add-only follow-up' >> "$TMP_COMMIT_SPEC/tasks.md"
printf '%s\n' 'add-only task churn' >> "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" commit -qm "add-only task churn"
set +e
task_add_output=$(validate_iteration_commit_history "$TMP_COMMIT_REPO" "$task_add_head" "$task_add_state" "$task_add_ids" "$task_add_completed_ids" 0 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md" 2>&1)
task_add_exit=$?
set -e
assert_eq "add-only task churn validation exits one" "1" "$task_add_exit"
assert_true "add-only task churn reports failed/no-work HEAD advance" grep -q '^failed-iteration-advanced-head:' <<< "$task_add_output"

# A stale checked duplicate cannot satisfy progress for an unchecked duplicate
# with the same task ID.
printf '%s\n' '- [x] T015 Stale completed duplicate' '- [ ] T015 Open duplicate' '- [ ] T016 Open task' >> "$TMP_COMMIT_SPEC/tasks.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md"
git -C "$TMP_COMMIT_REPO" commit -qm "prepare duplicate stale completion"
duplicate_stale_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
duplicate_stale_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
duplicate_stale_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
duplicate_stale_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
printf '%s\n' '- [ ] T017 Add-only duplicate follow-up' >> "$TMP_COMMIT_SPEC/tasks.md"
printf '%s\n' '- duplicate stale completion should not count' >> "$TMP_COMMIT_SPEC/ralph-memory.md"
printf '%s\n' 'duplicate stale completion should not count' >> "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/ralph-memory.md" "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" commit -qm "duplicate stale add-only churn"
set +e
duplicate_stale_output=$(validate_iteration_commit_history "$TMP_COMMIT_REPO" "$duplicate_stale_head" "$duplicate_stale_state" "$duplicate_stale_ids" "$duplicate_stale_completed_ids" 0 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md" 2>&1)
duplicate_stale_exit=$?
set -e
assert_eq "duplicate stale checked task validation exits one" "1" "$duplicate_stale_exit"
assert_true "duplicate stale checked task is not counted as progress" grep -q '^failed-iteration-advanced-head:' <<< "$duplicate_stale_output"

# A task that was already checked before the agent started cannot be counted as
# progress just because the agent commits that pre-existing dirty task state.
printf '%s\n' '- [ ] T013 Dirty-before-agent work' '- [ ] T014 Still-open work' >> "$TMP_COMMIT_SPEC/tasks.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md"
git -C "$TMP_COMMIT_REPO" commit -qm "prepare dirty pre-agent task state"
dirty_pre_agent_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
sed -i.bak 's/- \[ \] T013/- [x] T013/' "$TMP_COMMIT_SPEC/tasks.md"
rm -f "$TMP_COMMIT_SPEC/tasks.md.bak"
dirty_pre_agent_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
dirty_pre_agent_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
dirty_pre_agent_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
printf '%s\n' '- pre-existing dirty task state committed' >> "$TMP_COMMIT_SPEC/ralph-memory.md"
printf '%s\n' 'pre-existing dirty task state committed' >> "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/ralph-memory.md" "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" commit -qm "commit pre-existing dirty task state"
set +e
dirty_pre_agent_output=$(validate_iteration_commit_history "$TMP_COMMIT_REPO" "$dirty_pre_agent_head" "$dirty_pre_agent_state" "$dirty_pre_agent_ids" "$dirty_pre_agent_completed_ids" 0 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md" 2>&1)
dirty_pre_agent_exit=$?
set -e
assert_eq "pre-existing dirty task completion validation exits one" "1" "$dirty_pre_agent_exit"
assert_true "pre-existing dirty task completion is not counted as progress" grep -q '^failed-iteration-advanced-head:' <<< "$dirty_pre_agent_output"

# An earlier state-only checkpoint cannot borrow task advancement from a later
# commit in the same iteration range.
printf '%s\n' '- [ ] T020 Multi-commit review' >> "$TMP_COMMIT_SPEC/tasks.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md"
git -C "$TMP_COMMIT_REPO" commit -qm "prepare multi-commit review"
multi_head=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
multi_state=$(get_task_state_snapshot "$TMP_COMMIT_SPEC/tasks.md")
multi_ids=$(get_incomplete_task_ids "$TMP_COMMIT_SPEC/tasks.md")
multi_completed_ids=$(get_completed_task_ids "$TMP_COMMIT_SPEC/tasks.md")
multi_before=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
printf '%s\n' '' >> "$TMP_COMMIT_SPEC/tasks.md"
printf '%s\n' '- premature checkpoint' >> "$TMP_COMMIT_SPEC/ralph-memory.md"
printf '%s\n' 'premature checkpoint' >> "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/ralph-memory.md" "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" commit -qm "state-only checkpoint"
checkpoint_commit=$(get_git_head_snapshot "$TMP_COMMIT_REPO")
sed -i.bak 's/- \[ \] T020/- [x] T020/' "$TMP_COMMIT_SPEC/tasks.md"
rm -f "$TMP_COMMIT_SPEC/tasks.md.bak"
printf '%s\n' '- multi-commit review completed' >> "$TMP_COMMIT_SPEC/ralph-memory.md"
printf '%s\n' 'multi-commit review completed' >> "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" add "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/ralph-memory.md" "$TMP_COMMIT_SPEC/progress.md"
git -C "$TMP_COMMIT_REPO" commit -qm "complete multi-commit review"
multi_after=$(get_incomplete_task_count "$TMP_COMMIT_SPEC/tasks.md")
set +e
multi_output=$(validate_iteration_commit_history "$TMP_COMMIT_REPO" "$multi_head" "$multi_state" "$multi_ids" "$multi_completed_ids" 0 "$TMP_COMMIT_SPEC/tasks.md" "$TMP_COMMIT_SPEC/progress.md" "$TMP_COMMIT_SPEC/ralph-memory.md" 2>&1)
multi_exit=$?
set -e
assert_eq "multi-commit state-only checkpoint validation exits one" "1" "$multi_exit"
assert_true "earlier checkpoint cannot borrow later task completion" grep -q "^bookkeeping-only: commit $checkpoint_commit " <<< "$multi_output"

rm -rf "$TMP_COMMIT_REPO"

#endregion

#region Tests: partial user-story commit (issue #50)

section "partial user-story commit (issue #50)"

# A validated subset of a multi-task story is a complete work unit. Committing it
# with a coordinated transaction (advanced HEAD, reduced count) is accepted even
# though later tasks in the same story remain incomplete.
TMP_PARTIAL_REPO=$(mktemp -d)
git -C "$TMP_PARTIAL_REPO" init -q
git -C "$TMP_PARTIAL_REPO" config user.name "Ralph Test"
git -C "$TMP_PARTIAL_REPO" config user.email "ralph@example.test"
TMP_PARTIAL_SPEC="$TMP_PARTIAL_REPO/specs/test-feature"
mkdir -p "$TMP_PARTIAL_SPEC"
printf '%s\n' '- [ ] T001 US1 first task' '- [ ] T002 US1 second task' '- [ ] T003 US1 third task' > "$TMP_PARTIAL_SPEC/tasks.md"
cp "$FIXTURE_DIR/ralph-memory-valid-active.md" "$TMP_PARTIAL_SPEC/ralph-memory.md"
printf '%s\n' '# Ralph Progress Log' > "$TMP_PARTIAL_SPEC/progress.md"
printf '%s\n' 'initial' > "$TMP_PARTIAL_REPO/source.txt"
git -C "$TMP_PARTIAL_REPO" add .
git -C "$TMP_PARTIAL_REPO" commit -qm "initial"

# T005: partial subset committed as a coordinated work unit is accepted.
partial_head=$(get_git_head_snapshot "$TMP_PARTIAL_REPO")
partial_state=$(get_task_state_snapshot "$TMP_PARTIAL_SPEC/tasks.md")
partial_ids=$(get_incomplete_task_ids "$TMP_PARTIAL_SPEC/tasks.md")
partial_completed_ids=$(get_completed_task_ids "$TMP_PARTIAL_SPEC/tasks.md")
partial_before=$(get_incomplete_task_count "$TMP_PARTIAL_SPEC/tasks.md")
printf '%s\n' 'partial subset work' >> "$TMP_PARTIAL_REPO/source.txt"
sed -i.bak 's/- \[ \] T001/- [x] T001/' "$TMP_PARTIAL_SPEC/tasks.md"
rm -f "$TMP_PARTIAL_SPEC/tasks.md.bak"
printf '%s\n' '- partial subset learning' >> "$TMP_PARTIAL_SPEC/ralph-memory.md"
printf '%s\n' 'partial subset committed' >> "$TMP_PARTIAL_SPEC/progress.md"
git -C "$TMP_PARTIAL_REPO" add .
git -C "$TMP_PARTIAL_REPO" commit -qm "feat: complete first task of story"
partial_after=$(get_incomplete_task_count "$TMP_PARTIAL_SPEC/tasks.md")
assert_true "accepts partial-story subset committed as coordinated work unit" validate_iteration_commit_history "$TMP_PARTIAL_REPO" "$partial_head" "$partial_state" "$partial_ids" "$partial_completed_ids" 0 "$TMP_PARTIAL_SPEC/tasks.md" "$TMP_PARTIAL_SPEC/progress.md" "$TMP_PARTIAL_SPEC/ralph-memory.md"
assert_true "partial subset leaves later tasks incomplete" test "$partial_after" -eq 2
assert_true "partial subset advances HEAD" test "$partial_head" != "$(get_git_head_snapshot "$TMP_PARTIAL_REPO")"

# T006: sequential coordinated commits complete the remaining story tasks; each
# iteration commits its own validated subset and the story finishes across commits.
second_head=$(get_git_head_snapshot "$TMP_PARTIAL_REPO")
second_state=$(get_task_state_snapshot "$TMP_PARTIAL_SPEC/tasks.md")
second_ids=$(get_incomplete_task_ids "$TMP_PARTIAL_SPEC/tasks.md")
second_completed_ids=$(get_completed_task_ids "$TMP_PARTIAL_SPEC/tasks.md")
second_before=$(get_incomplete_task_count "$TMP_PARTIAL_SPEC/tasks.md")
printf '%s\n' 'second subset work' >> "$TMP_PARTIAL_REPO/source.txt"
sed -i.bak 's/- \[ \] T002/- [x] T002/' "$TMP_PARTIAL_SPEC/tasks.md"
rm -f "$TMP_PARTIAL_SPEC/tasks.md.bak"
printf '%s\n' '- second subset learning' >> "$TMP_PARTIAL_SPEC/ralph-memory.md"
printf '%s\n' 'second subset committed' >> "$TMP_PARTIAL_SPEC/progress.md"
git -C "$TMP_PARTIAL_REPO" add .
git -C "$TMP_PARTIAL_REPO" commit -qm "feat: complete second task of story"
second_after=$(get_incomplete_task_count "$TMP_PARTIAL_SPEC/tasks.md")
assert_true "accepts second sequential partial-story work unit" validate_iteration_commit_history "$TMP_PARTIAL_REPO" "$second_head" "$second_state" "$second_ids" "$second_completed_ids" 0 "$TMP_PARTIAL_SPEC/tasks.md" "$TMP_PARTIAL_SPEC/progress.md" "$TMP_PARTIAL_SPEC/ralph-memory.md"

third_head=$(get_git_head_snapshot "$TMP_PARTIAL_REPO")
third_state=$(get_task_state_snapshot "$TMP_PARTIAL_SPEC/tasks.md")
third_ids=$(get_incomplete_task_ids "$TMP_PARTIAL_SPEC/tasks.md")
third_completed_ids=$(get_completed_task_ids "$TMP_PARTIAL_SPEC/tasks.md")
third_before=$(get_incomplete_task_count "$TMP_PARTIAL_SPEC/tasks.md")
printf '%s\n' 'third subset work' >> "$TMP_PARTIAL_REPO/source.txt"
sed -i.bak 's/- \[ \] T003/- [x] T003/' "$TMP_PARTIAL_SPEC/tasks.md"
rm -f "$TMP_PARTIAL_SPEC/tasks.md.bak"
printf '%s\n' '- third subset learning' >> "$TMP_PARTIAL_SPEC/ralph-memory.md"
printf '%s\n' 'third subset committed' >> "$TMP_PARTIAL_SPEC/progress.md"
git -C "$TMP_PARTIAL_REPO" add .
git -C "$TMP_PARTIAL_REPO" commit -qm "feat: complete final task of story"
third_after=$(get_incomplete_task_count "$TMP_PARTIAL_SPEC/tasks.md")
assert_true "accepts final sequential partial-story work unit" validate_iteration_commit_history "$TMP_PARTIAL_REPO" "$third_head" "$third_state" "$third_ids" "$third_completed_ids" 0 "$TMP_PARTIAL_SPEC/tasks.md" "$TMP_PARTIAL_SPEC/progress.md" "$TMP_PARTIAL_SPEC/ralph-memory.md"
assert_true "story completed across sequential coordinated commits" test "$third_after" -eq 0

# T010: a validated subset that reduces the incomplete count without committing
# (unchanged HEAD) is the exact contradiction issue #50 forbids and is rejected.
uncommitted_head=$(get_git_head_snapshot "$TMP_PARTIAL_REPO")
uncommitted_state=$(get_task_state_snapshot "$TMP_PARTIAL_SPEC/tasks.md")
printf '%s\n' '- [ ] T004 Later work' >> "$TMP_PARTIAL_SPEC/tasks.md"
git -C "$TMP_PARTIAL_REPO" add . && git -C "$TMP_PARTIAL_REPO" commit -qm "chore: queue later task"
reset_head=$(get_git_head_snapshot "$TMP_PARTIAL_REPO")
reset_state=$(get_task_state_snapshot "$TMP_PARTIAL_SPEC/tasks.md")
reset_ids=$(get_incomplete_task_ids "$TMP_PARTIAL_SPEC/tasks.md")
reset_completed_ids=$(get_completed_task_ids "$TMP_PARTIAL_SPEC/tasks.md")
reset_before=$(get_incomplete_task_count "$TMP_PARTIAL_SPEC/tasks.md")
sed -i.bak 's/- \[ \] T004/- [x] T004/' "$TMP_PARTIAL_SPEC/tasks.md"
rm -f "$TMP_PARTIAL_SPEC/tasks.md.bak"
reset_after=$(get_incomplete_task_count "$TMP_PARTIAL_SPEC/tasks.md")
reject_output=$(validate_iteration_commit_history "$TMP_PARTIAL_REPO" "$reset_head" "$reset_state" "$reset_ids" "$reset_completed_ids" 0 "$TMP_PARTIAL_SPEC/tasks.md" "$TMP_PARTIAL_SPEC/progress.md" "$TMP_PARTIAL_SPEC/ralph-memory.md" 2>&1) && reject_status=0 || reject_status=$?
assert_true "rejects validated subset left uncommitted with unchanged HEAD" test "$reject_status" -ne 0
assert_true "uncommitted subset reports coordinated-commit-invalid" grep -q 'coordinated-commit-invalid' <<< "$reject_output"
git -C "$TMP_PARTIAL_REPO" checkout -q -- "$TMP_PARTIAL_SPEC/tasks.md"

# T011: a failed/no-work iteration that edits tasks.md without reducing the count
# marks no task complete and is rejected as failed-iteration-task-state.
failed_state_head=$(get_git_head_snapshot "$TMP_PARTIAL_REPO")
failed_state_snapshot=$(get_task_state_snapshot "$TMP_PARTIAL_SPEC/tasks.md")
failed_state_ids=$(get_incomplete_task_ids "$TMP_PARTIAL_SPEC/tasks.md")
failed_state_completed_ids=$(get_completed_task_ids "$TMP_PARTIAL_SPEC/tasks.md")
failed_state_before=$(get_incomplete_task_count "$TMP_PARTIAL_SPEC/tasks.md")
sed -i.bak 's/- \[ \] T004 Later work/- [ ] T004 Later work reworded/' "$TMP_PARTIAL_SPEC/tasks.md"
rm -f "$TMP_PARTIAL_SPEC/tasks.md.bak"
failed_state_after=$(get_incomplete_task_count "$TMP_PARTIAL_SPEC/tasks.md")
failed_state_output=$(validate_iteration_commit_history "$TMP_PARTIAL_REPO" "$failed_state_head" "$failed_state_snapshot" "$failed_state_ids" "$failed_state_completed_ids" 7 "$TMP_PARTIAL_SPEC/tasks.md" "$TMP_PARTIAL_SPEC/progress.md" "$TMP_PARTIAL_SPEC/ralph-memory.md" 2>&1) && failed_state_status=0 || failed_state_status=$?
assert_true "rejects failed iteration that edits tasks without reducing count" test "$failed_state_status" -ne 0
assert_true "failed iteration reports failed-iteration-task-state" grep -q 'failed-iteration-task-state' <<< "$failed_state_output"

rm -rf "$TMP_PARTIAL_REPO"

#endregion

#region Tests: Ralph memory preparation

section "Ralph memory preparation"

TMP_MEMORY_ROOT=$(mktemp -d)
MEMORY_TEMPLATE="$REPO_ROOT/templates/ralph-memory.md"
MEMORY_FILE="$TMP_MEMORY_ROOT/ralph-memory.md"

prepare_ralph_memory "$MEMORY_TEMPLATE" "$MEMORY_FILE" "test-feature" >/dev/null 2>&1
assert_true "renders missing memory from shared template" test -f "$MEMORY_FILE"
assert_true "renders exact feature identity" grep -Fxq "Feature: test-feature" "$MEMORY_FILE"
assert_true "renders parseable UTC timestamp" grep -Eq '^Started: [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$MEMORY_FILE"
assert_false "resolves every declared template token" grep -Eq '\{\{[^}]+\}\}' "$MEMORY_FILE"
assert_true "rendered memory validates" validate_ralph_memory_file "$MEMORY_TEMPLATE" "$MEMORY_FILE" "test-feature"

expected_headings="# Ralph Memory
## Codebase Patterns
## Decisions
## Gotchas
## Reusable Commands
## Do Not Repeat
## Current Handoff"
actual_headings=$(awk '/^# / || /^## / { print }' "$MEMORY_FILE")
assert_eq "parity contract uses canonical heading set and order" "$expected_headings" "$actual_headings"
assert_eq "parity contract has one Feature metadata field" "1" "$(grep -c '^Feature: test-feature$' "$MEMORY_FILE")"
assert_eq "parity contract has one Started metadata field" "1" "$(grep -Ec '^Started: [0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$MEMORY_FILE")"

cp "$FIXTURE_DIR/ralph-memory-valid-active.md" "$MEMORY_FILE"
cp "$MEMORY_FILE" "$TMP_MEMORY_ROOT/valid.before"
prepare_ralph_memory "$MEMORY_TEMPLATE" "$MEMORY_FILE" "test-feature" >/dev/null 2>&1
assert_true "preserves an existing valid memory byte-for-byte" cmp -s "$TMP_MEMORY_ROOT/valid.before" "$MEMORY_FILE"

CRLF_ACTIVE_MEMORY="$TMP_MEMORY_ROOT/valid-active-crlf.md"
awk '{ sub(/\r$/, ""); printf "%s\r\n", $0 }' "$FIXTURE_DIR/ralph-memory-valid-active.md" > "$CRLF_ACTIVE_MEMORY"
cp "$CRLF_ACTIVE_MEMORY" "$TMP_MEMORY_ROOT/valid-active-crlf.before"
assert_true "accepts CRLF feature memory by semantic structure" validate_ralph_memory_file "$MEMORY_TEMPLATE" "$CRLF_ACTIVE_MEMORY" "test-feature"
assert_true "preserves valid CRLF feature memory byte-for-byte" prepare_ralph_memory "$MEMORY_TEMPLATE" "$CRLF_ACTIVE_MEMORY" "test-feature"
assert_true "CRLF preparation performs no normalization" cmp -s "$TMP_MEMORY_ROOT/valid-active-crlf.before" "$CRLF_ACTIVE_MEMORY"

CRLF_COMPLETE_MEMORY="$TMP_MEMORY_ROOT/valid-complete-crlf.md"
awk '{ sub(/\r$/, ""); printf "%s\r\n", $0 }' "$FIXTURE_DIR/ralph-memory-valid-complete.md" > "$CRLF_COMPLETE_MEMORY"
assert_true "accepts terminal handoff in CRLF feature memory" validate_ralph_memory_file "$MEMORY_TEMPLATE" "$CRLF_COMPLETE_MEMORY" "test-feature" true

cp "$FIXTURE_DIR/ralph-memory-malformed.md" "$MEMORY_FILE"
cp "$MEMORY_FILE" "$TMP_MEMORY_ROOT/malformed.before"
set +e
malformed_output=$(prepare_ralph_memory "$MEMORY_TEMPLATE" "$MEMORY_FILE" "test-feature" 2>&1)
malformed_exit=$?
set -e
assert_eq "aggregate malformed memory exits one" "1" "$malformed_exit"
for category in title-invalid feature-invalid started-invalid section-missing section-duplicate section-unexpected section-order token-unresolved; do
    assert_true "reports aggregate defect $category" grep -q "^$category:" <<< "$malformed_output"
done
expected_categories="feature-invalid
section-duplicate
section-missing
section-order
section-unexpected
started-invalid
title-invalid
token-unresolved"
actual_categories=$(sed -n 's/^\([a-z-]*\):.*/\1/p' <<< "$malformed_output" | LC_ALL=C sort -u)
assert_eq "parity contract reports only canonical diagnostic categories" "$expected_categories" "$actual_categories"
assert_true "preserves malformed memory byte-for-byte" cmp -s "$TMP_MEMORY_ROOT/malformed.before" "$MEMORY_FILE"

INVALID_TEMPLATE="$TMP_MEMORY_ROOT/invalid-template.md"
printf '%s\n' '# Ralph Memory' 'Feature: {{FEATURE_NAME}}' > "$INVALID_TEMPLATE"
set +e
invalid_template_output=$(prepare_ralph_memory "$INVALID_TEMPLATE" "$TMP_MEMORY_ROOT/from-invalid.md" "test-feature" 2>&1)
invalid_template_exit=$?
set -e
assert_eq "invalid shared template exits one" "1" "$invalid_template_exit"
assert_true "invalid shared template reports template-unavailable" grep -q '^template-unavailable:' <<< "$invalid_template_output"
assert_false "invalid shared template creates no feature memory" test -e "$TMP_MEMORY_ROOT/from-invalid.md"

rm -rf "$TMP_MEMORY_ROOT"

#endregion

#region Tests: full-script memory preflight

section "full-script memory preflight"

TMP_PREFLIGHT_REPO=$(mktemp -d)
TMP_PREFLIGHT_SPEC="$TMP_PREFLIGHT_REPO/specs/test-feature"
mkdir -p "$TMP_PREFLIGHT_SPEC"
printf '%s\n' '- [ ] T001 Keep working' > "$TMP_PREFLIGHT_SPEC/tasks.md"

FAKE_PREFLIGHT_CLI="$TMP_PREFLIGHT_REPO/copilot"
cat > "$FAKE_PREFLIGHT_CLI" << 'FAKEPREFLIGHT'
#!/usr/bin/env bash
if [[ -f "$RALPH_TEST_MEMORY_PATH" ]] && grep -Fxq 'Feature: test-feature' "$RALPH_TEST_MEMORY_PATH"; then
    printf '%s\n' 'MEMORY_READY_BEFORE_AGENT'
else
    printf '%s\n' 'MEMORY_MISSING_AT_AGENT'
fi
exit 0
FAKEPREFLIGHT
chmod +x "$FAKE_PREFLIGHT_CLI"

set +e
preflight_output=$(cd "$TMP_PREFLIGHT_REPO" && RALPH_TEST_MEMORY_PATH="$TMP_PREFLIGHT_SPEC/ralph-memory.md" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_PREFLIGHT_SPEC/tasks.md" --spec-dir "$TMP_PREFLIGHT_SPEC" --max-iterations 1 --model "fake-model" --agent-cli "$FAKE_PREFLIGHT_CLI" 2>&1)
preflight_exit=$?
set -e
assert_eq "prepared-memory run reaches iteration limit" "1" "$preflight_exit"
assert_true "prepares memory before fake agent invocation" grep -q 'MEMORY_READY_BEFORE_AGENT' <<< "$preflight_output"

cp "$FIXTURE_DIR/ralph-memory-malformed.md" "$TMP_PREFLIGHT_SPEC/ralph-memory.md"
cp "$TMP_PREFLIGHT_SPEC/ralph-memory.md" "$TMP_PREFLIGHT_REPO/malformed.before"
set +e
blocked_output=$(cd "$TMP_PREFLIGHT_REPO" && RALPH_TEST_MEMORY_PATH="$TMP_PREFLIGHT_SPEC/ralph-memory.md" bash "$SOURCE_SCRIPT" --feature-name "test-feature" --tasks-path "$TMP_PREFLIGHT_SPEC/tasks.md" --spec-dir "$TMP_PREFLIGHT_SPEC" --max-iterations 1 --model "fake-model" --agent-cli "$FAKE_PREFLIGHT_CLI" 2>&1)
blocked_exit=$?
set -e
assert_eq "malformed preflight exits one" "1" "$blocked_exit"
assert_false "malformed preflight never invokes agent" grep -q 'MEMORY_.*_AGENT' <<< "$blocked_output"
assert_true "malformed preflight preserves exact bytes" cmp -s "$TMP_PREFLIGHT_REPO/malformed.before" "$TMP_PREFLIGHT_SPEC/ralph-memory.md"

rm -rf "$TMP_PREFLIGHT_REPO"

#endregion

#region Tests: run command guardrails

section "run command guardrails"

assert_true "run treats input as launcher arguments only" grep -q "launcher arguments only" "$RUN_COMMAND"
assert_true "run ignores free-form implementation requests" grep -q "Free-form requests such as" "$RUN_COMMAND"
assert_true "run forbids inline implementation" grep -q "MUST NOT.*implement tasks" "$RUN_COMMAND"
assert_true "run warns that ignored text comes from tasks.md scope" grep -q "Ralph selects work from.*tasks.md" "$RUN_COMMAND"

#endregion

#region Tests: get_incomplete_task_count

section "get_incomplete_task_count"

# Missing file → 0
result=$(get_incomplete_task_count "/tmp/_ralph_test_nonexistent_$$")
assert_eq "missing file returns 0" "0" "$result"

# Empty file → 0
TMPFILE=$(mktemp)
result=$(get_incomplete_task_count "$TMPFILE")
assert_eq "empty file returns 0" "0" "$result"
rm -f "$TMPFILE"

# File with no task checkboxes → 0
result=$(get_incomplete_task_count "$FIXTURE_DIR/tasks-empty.md")
assert_eq "no checkboxes returns 0" "0" "$result"

# All tasks done → 0
result=$(get_incomplete_task_count "$FIXTURE_DIR/tasks-all-done.md")
assert_eq "all done returns 0" "0" "$result"

# Mixed tasks → correct incomplete count (3)
result=$(get_incomplete_task_count "$FIXTURE_DIR/tasks-mixed.md")
assert_eq "mixed tasks returns 3" "3" "$result"

# Result is a valid integer for arithmetic comparison
result=$(get_incomplete_task_count "$FIXTURE_DIR/tasks-empty.md")
assert_true "result is arithmetic-safe (0)" test "$result" -eq 0

result=$(get_incomplete_task_count "$FIXTURE_DIR/tasks-mixed.md")
assert_true "result is arithmetic-safe (3)" test "$result" -eq 3

# Single-line result (no double output regression)
result=$(get_incomplete_task_count "$FIXTURE_DIR/tasks-empty.md")
line_count=$(printf '%s\n' "$result" | wc -l | tr -d ' ')
assert_eq "single-line output (regression #1)" "1" "$line_count"

TMP_TASK_IDS=$(mktemp)
printf '%s\n' \
    '- [ ] T001 First open task' \
    '- [ ] T001 Duplicate open task' \
    '- [x] T002 Completed task' \
    '- [X] T003 Uppercase completed task' \
    '- [ ] T004 Another open task' > "$TMP_TASK_IDS"
assert_eq "unique incomplete task ids are extracted" $'T001\nT004' "$(get_incomplete_task_ids "$TMP_TASK_IDS")"
assert_eq "unique completed task ids are extracted" $'T002\nT003' "$(get_completed_task_ids "$TMP_TASK_IDS")"
assert_eq "completed existing ids require checked after-state" "1" "$(count_completed_task_ids $'T001\nT002' "" $'T002\nT003')"
assert_eq "completed existing ids ignore stale checked before-state" "0" "$(count_completed_task_ids $'T001\nT002' "T001" "T001")"
assert_eq "added unchecked ids ignore existing before-state" "1" "$(count_added_unchecked_task_ids $'T001\nT002' $'T002\nT004')"
rm -f "$TMP_TASK_IDS"

# Task IDs wrapped in Markdown emphasis are still task IDs. Without this, a
# completed work unit written as `- [x] **T1. ...**` yields no completed IDs and
# the iteration is rejected as failed-iteration-advanced-head.
TMP_EMPHASIS_IDS=$(mktemp)
printf '%s\n' \
    '- [ ] **T1. Bold open task.**' \
    '- [x] **T2.** Bold completed task' \
    '- [ ] __T3__ Underscore open task' \
    '- [ ] *T4* Italic open task' \
    '- [ ] Task without an ID that mentions T9' > "$TMP_EMPHASIS_IDS"
assert_eq "emphasized incomplete task ids are extracted" $'T1\nT3\nT4' "$(get_incomplete_task_ids "$TMP_EMPHASIS_IDS")"
assert_eq "emphasized completed task ids are extracted" "T2" "$(get_completed_task_ids "$TMP_EMPHASIS_IDS")"
rm -f "$TMP_EMPHASIS_IDS"

TMP_EMPHASIS_REPO=$(mktemp -d)
git -C "$TMP_EMPHASIS_REPO" init -q
git -C "$TMP_EMPHASIS_REPO" config user.email "test@example.com"
git -C "$TMP_EMPHASIS_REPO" config user.name "Test"
printf '%s\n' '- [x] **T1. Done.**' '- [ ] **T2. Open.**' > "$TMP_EMPHASIS_REPO/tasks.md"
git -C "$TMP_EMPHASIS_REPO" add tasks.md
git -C "$TMP_EMPHASIS_REPO" commit -q -m "tasks"
assert_eq "emphasized incomplete ids are read at a commit" "T2" "$(get_incomplete_task_ids_at_commit "$TMP_EMPHASIS_REPO" HEAD tasks.md)"
assert_eq "emphasized completed ids are read at a commit" "T1" "$(get_completed_task_ids_at_commit "$TMP_EMPHASIS_REPO" HEAD tasks.md)"
rm -rf "$TMP_EMPHASIS_REPO"

#endregion

#region Tests: test_completion_signal

section "test_completion_signal"

assert_false "rejects signal embedded in prose" test_completion_signal "Some output <promise>COMPLETE</promise> more text"

assert_false "rejects negated prose mention (regression)" test_completion_signal "stopping here; no <promise>COMPLETE</promise>."

assert_false "rejects output without signal" test_completion_signal "Some output without the signal"

assert_false "rejects empty string" test_completion_signal ""

assert_true "detects signal on its own line" test_completion_signal "line1
<promise>COMPLETE</promise>
line3"

assert_true "detects signal wrapped in backticks on its own line" test_completion_signal 'line1
`<promise>COMPLETE</promise>`
line3'

#endregion

#region Tests: load_ralph_config

section "load_ralph_config"

# Create a temp directory mimicking the expected config structure
TMP_REPO=$(mktemp -d)
CONFIG_DIR="$TMP_REPO/.specify/extensions/ralph"
mkdir -p "$CONFIG_DIR"
cp "$FIXTURE_DIR/ralph-config-valid.yml" "$CONFIG_DIR/ralph-config.yml"

# Reset config variables
CONFIG_MODEL=""
CONFIG_MAX_ITERATIONS=""
CONFIG_AGENT_CLI=""
CONFIG_COMMIT_STYLE=""
CONFIG_COMMIT_SCOPE=""
CONFIG_COMMIT_ISSUE=""

load_ralph_config "$TMP_REPO"

assert_eq "loads model from config" "gpt-4o" "$CONFIG_MODEL"
assert_eq "loads max_iterations from config" "5" "$CONFIG_MAX_ITERATIONS"
assert_eq "loads agent_cli from config" "my-custom-cli" "$CONFIG_AGENT_CLI"

# Reset and test with missing config
CONFIG_MODEL=""
CONFIG_MAX_ITERATIONS=""
CONFIG_AGENT_CLI=""
CONFIG_COMMIT_STYLE=""
CONFIG_COMMIT_SCOPE=""
CONFIG_COMMIT_ISSUE=""

load_ralph_config "/tmp/_ralph_test_no_config_$$"

assert_eq "missing config leaves model empty" "" "$CONFIG_MODEL"
assert_eq "missing config leaves max_iterations empty" "" "$CONFIG_MAX_ITERATIONS"
assert_eq "missing config leaves agent_cli empty" "" "$CONFIG_AGENT_CLI"

# Test local config overrides project config
cat > "$CONFIG_DIR/ralph-config.local.yml" << 'LOCALCFG'
model: "local-model"
max_iterations: 20
LOCALCFG

CONFIG_MODEL=""
CONFIG_MAX_ITERATIONS=""
CONFIG_AGENT_CLI=""
CONFIG_COMMIT_STYLE=""
CONFIG_COMMIT_SCOPE=""
CONFIG_COMMIT_ISSUE=""

load_ralph_config "$TMP_REPO"

assert_eq "local config overrides model" "local-model" "$CONFIG_MODEL"
assert_eq "local config overrides max_iterations" "20" "$CONFIG_MAX_ITERATIONS"
assert_eq "local config inherits agent_cli from project" "my-custom-cli" "$CONFIG_AGENT_CLI"

rm -f "$CONFIG_DIR/ralph-config.local.yml"

cat > "$CONFIG_DIR/ralph-config.yml" << 'INLINECFG'
model: "commented-model" # copied sample keeps inline comments
max_iterations: 7 # copied sample keeps inline comments
agent_cli: "codex" # copied sample keeps inline comments
commit:
  style: "legacy"      # legacy | conventional
  scope: "ralph"       # optional; used only for conventional style; default: ralph
  issue: "auto"        # optional; infers #<issue> from branch numeric prefix
INLINECFG

CONFIG_MODEL=""
CONFIG_MAX_ITERATIONS=""
CONFIG_AGENT_CLI=""
CONFIG_COMMIT_STYLE=""
CONFIG_COMMIT_SCOPE=""
CONFIG_COMMIT_ISSUE=""

load_ralph_config "$TMP_REPO"

assert_eq "inline comments preserve quoted model value" "commented-model" "$CONFIG_MODEL"
assert_eq "inline comments preserve numeric max iterations value" "7" "$CONFIG_MAX_ITERATIONS"
assert_eq "inline comments preserve quoted agent cli value" "codex" "$CONFIG_AGENT_CLI"
assert_eq "inline comments preserve quoted commit style" "legacy" "$CONFIG_COMMIT_STYLE"
assert_eq "inline comments preserve quoted commit scope" "ralph" "$CONFIG_COMMIT_SCOPE"
assert_eq "inline comments preserve quoted commit issue" "auto" "$CONFIG_COMMIT_ISSUE"

cat > "$CONFIG_DIR/ralph-config.yml" << 'UNQUOTEDINLINECFG'
commit:
  style: conventional # legacy | conventional
  scope: myapp # optional; used only for conventional style
  issue: auto # optional; infers #<issue> from branch numeric prefix
UNQUOTEDINLINECFG

CONFIG_MODEL=""
CONFIG_MAX_ITERATIONS=""
CONFIG_AGENT_CLI=""
CONFIG_COMMIT_STYLE=""
CONFIG_COMMIT_SCOPE=""
CONFIG_COMMIT_ISSUE=""

load_ralph_config "$TMP_REPO"

assert_eq "inline comments preserve unquoted commit style" "conventional" "$CONFIG_COMMIT_STYLE"
assert_eq "inline comments preserve unquoted commit scope" "myapp" "$CONFIG_COMMIT_SCOPE"
assert_eq "inline comments preserve unquoted commit issue" "auto" "$CONFIG_COMMIT_ISSUE"

rm -rf "$TMP_REPO"

#endregion

#region Tests: get_agent_cli_kind

section "get_agent_cli_kind"

assert_eq "detects copilot" "copilot" "$(get_agent_cli_kind "copilot")"
assert_eq "detects codex" "codex" "$(get_agent_cli_kind "codex")"
assert_eq "detects codex path" "codex" "$(get_agent_cli_kind "/usr/local/bin/codex")"
assert_eq "detects codex exe path" "codex" "$(get_agent_cli_kind "C:\\Tools\\codex.exe")"
assert_eq "detects claude" "claude" "$(get_agent_cli_kind "claude")"
assert_eq "detects claude path" "claude" "$(get_agent_cli_kind "/usr/local/bin/claude")"
assert_eq "detects opencode" "opencode" "$(get_agent_cli_kind "opencode")"
assert_eq "detects opencode path with spaces" "opencode" "$(get_agent_cli_kind "/opt/Agent Tools/opencode")"
assert_eq "detects mixed-case opencode exe" "opencode" "$(get_agent_cli_kind 'C:\Agent Tools\OpenCode.EXE')"
assert_eq "detects opencode cmd" "opencode" "$(get_agent_cli_kind 'C:\Tools\opencode.cmd')"
assert_eq "detects opencode bat" "opencode" "$(get_agent_cli_kind 'C:\Tools\opencode.bat')"
assert_eq "rejects similarly named wrapper" "unsupported" "$(get_agent_cli_kind "opencode-wrapper")"
assert_eq "detects agy" "agy" "$(get_agent_cli_kind "agy")"
assert_eq "detects agy path with spaces" "agy" "$(get_agent_cli_kind "/opt/Agent Tools/agy")"
assert_eq "detects mixed-case agy exe" "agy" "$(get_agent_cli_kind 'C:\Agent Tools\AGY.EXE')"
assert_eq "rejects agy cmd batch launcher" "unsupported" "$(get_agent_cli_kind 'C:\Tools\agy.cmd')"
assert_eq "rejects agy bat batch launcher" "unsupported" "$(get_agent_cli_kind 'C:\Tools\agy.bat')"
assert_eq "rejects similarly named agy wrapper" "unsupported" "$(get_agent_cli_kind "agy-wrapper")"
assert_eq "rejects unsupported cli" "unsupported" "$(get_agent_cli_kind "my-custom-cli")"

#endregion

#region Tests: Spec Kit integration command resolution

section "Spec Kit integration command resolution"

TMP_INTEGRATION_REPO=$(mktemp -d)
mkdir -p "$TMP_INTEGRATION_REPO/.specify"

assert_eq "missing integration defaults to dot separator" "." "$(get_specify_integration_invoke_separator "$TMP_INTEGRATION_REPO")"
assert_eq "dot separator keeps dotted command" "speckit.ralph.iterate" "$(build_integration_command_name "speckit.ralph.iterate" ".")"
assert_eq "dash separator builds skills command" "speckit-ralph-iterate" "$(build_integration_command_name "speckit.ralph.iterate" "-")"
assert_true "dash separator enables skills mode" is_copilot_skills_mode "-"
assert_false "dot separator disables skills mode" is_copilot_skills_mode "."
assert_eq "skills mode prompt uses slash command" "/speckit-ralph-iterate Iteration 1 - Complete one work unit from tasks.md" "$(build_copilot_iteration_prompt "speckit-ralph-iterate" "-" "Iteration 1 - Complete one work unit from tasks.md")"
assert_eq "agent mode prompt is plain prompt" "Iteration 1 - Complete one work unit from tasks.md" "$(build_copilot_iteration_prompt "speckit.ralph.iterate" "." "Iteration 1 - Complete one work unit from tasks.md")"

cat > "$TMP_INTEGRATION_REPO/.specify/integration.json" << 'JSON'
{
  "integration": "copilot",
  "raw_options": "--skills",
  "invoke_separator": "-"
}
JSON

separator=$(get_specify_integration_invoke_separator "$TMP_INTEGRATION_REPO")
agent_name=$(build_integration_command_name "speckit.ralph.iterate" "$separator")

assert_eq "reads copilot dash separator" "-" "$separator"
assert_eq "resolves copilot skills agent name" "speckit-ralph-iterate" "$agent_name"

printf '{\n  "integration": "copilot",\n  "raw_options": "--foo\t--skills"\n}\n' > "$TMP_INTEGRATION_REPO/.specify/integration.json"

assert_eq "raw skills option accepts whitespace separators" "-" "$(get_specify_integration_invoke_separator "$TMP_INTEGRATION_REPO")"

cat > "$TMP_INTEGRATION_REPO/.specify/integration.json" << 'JSON'
{
  "integration": "copilot",
  "invoke_separator": ".",
  "nested": { "invoke_separator": "-" }
}
JSON

assert_eq "field reader returns first matching value" "." "$(get_specify_integration_field "$TMP_INTEGRATION_REPO" "invoke_separator")"

cat > "$TMP_INTEGRATION_REPO/.specify/integration.json" << 'JSON'
{
  "integration": "copilot",
  "invoke_separator": "_"
}
JSON

assert_eq "invalid invoke separator falls back to dot" "." "$(get_specify_integration_invoke_separator "$TMP_INTEGRATION_REPO")"

cat > "$TMP_INTEGRATION_REPO/.specify/integration.json" << 'JSON'
{
  "integration": "copilot",
  "raw_options": "--skills"
}
JSON

assert_eq "raw skills option implies dash separator" "-" "$(get_specify_integration_invoke_separator "$TMP_INTEGRATION_REPO")"

cat > "$TMP_INTEGRATION_REPO/.specify/integration.json" << 'JSON'
{
  "integration": "codex",
  "raw_options": "--skills",
  "invoke_separator": "-"
}
JSON

assert_eq "ignores non-copilot separator for copilot path" "." "$(get_specify_integration_invoke_separator "$TMP_INTEGRATION_REPO")"

rm -rf "$TMP_INTEGRATION_REPO"

#endregion

#region Tests: is_agent_resolution_failure

section "is_agent_resolution_failure"

assert_true "detects missing agent" is_agent_resolution_failure "No such agent: speckit.ralph.iterate, available:"
assert_true "detects missing skill" is_agent_resolution_failure "No such skill: speckit-ralph-iterate"
assert_true "detects unknown option" is_agent_resolution_failure "error: unknown option '--skills'"
assert_false "ignores bare unknown option prose" is_agent_resolution_failure "The docs mention an unknown option in prose."
assert_false "ignores unrelated failure output" is_agent_resolution_failure "model request failed"

#endregion

#region Tests: build_iteration_prompt

section "build_iteration_prompt"

TMP_PROMPT_DIR=$(mktemp -d)
ITERATE_COMMAND_PATH="$TMP_PROMPT_DIR/iterate.md"
cat > "$ITERATE_COMMAND_PATH" << 'PROMPT'
## Stop Conditions
Output <promise>COMPLETE</promise> when done.
PROMPT

prompt=$(build_iteration_prompt 7)
assert_true "prompt includes iteration" grep -q "Ralph iteration 7" <<< "$prompt"
assert_true "prompt includes iterate command" grep -q "Stop Conditions" <<< "$prompt"
assert_true "prompt includes completion signal" grep -q "<promise>COMPLETE</promise>" <<< "$prompt"

rm -rf "$TMP_PROMPT_DIR"

#endregion

#region Tests: invoke_copilot_iteration

section "invoke_copilot_iteration"

TMP_COPILOT_DIR=$(mktemp -d)
FAKE_COPILOT="$TMP_COPILOT_DIR/copilot"
cat > "$FAKE_COPILOT" << 'FAKECOPILOT'
#!/usr/bin/env bash
printf 'ARGS:'
for arg in "$@"; do
    printf ' [%s]' "$arg"
done
printf '\n'
printf '%s\n' '-n literal output'
exit 0
FAKECOPILOT
chmod +x "$FAKE_COPILOT"

AGENT_CLI="$FAKE_COPILOT"
VERBOSE=false
OLD_TMPDIR="${TMPDIR:-}"
TMPDIR="$TMP_COPILOT_DIR"

COPILOT_STDERR="$TMP_COPILOT_DIR/copilot.stderr"
copilot_output=$(invoke_copilot_iteration "fake-model" 1 "$TMP_COPILOT_DIR" 2>"$COPILOT_STDERR")
assert_true "dot mode uses --agent" grep -Fq "[--agent] [speckit.ralph.iterate]" <<< "$copilot_output"
assert_true "dot mode sends plain prompt" grep -Fq "[-p] [Iteration 1 - Complete one work unit from tasks.md]" <<< "$copilot_output"
assert_true "preserves leading dash output" grep -Fxq -- "-n literal output" <<< "$copilot_output"
assert_true "streams leading dash output literally" grep -Fxq -- "-n literal output" "$COPILOT_STDERR"

mkdir -p "$TMP_COPILOT_DIR/.specify"
cat > "$TMP_COPILOT_DIR/.specify/integration.json" << 'JSON'
{
  "integration": "copilot",
  "raw_options": "--skills",
  "invoke_separator": "-"
}
JSON

copilot_output=$(invoke_copilot_iteration "fake-model" 2 "$TMP_COPILOT_DIR" 2>/dev/null)
assert_false "skills mode does not use --agent" grep -Fq "[--agent]" <<< "$copilot_output"
assert_true "skills mode sends slash command prompt" grep -Fq "[-p] [/speckit-ralph-iterate Iteration 2 - Complete one work unit from tasks.md]" <<< "$copilot_output"
assert_false "skills mode does not pass --skills runtime flag" grep -Fq "[--skills]" <<< "$copilot_output"
assert_false "removes copilot temp output files" compgen -G "$TMP_COPILOT_DIR/ralph-copilot-output.*"

if [[ -n "$OLD_TMPDIR" ]]; then
    TMPDIR="$OLD_TMPDIR"
else
    unset TMPDIR
fi

rm -rf "$TMP_COPILOT_DIR"

#endregion

#region Tests: fail-fast resolution guard

section "fail-fast resolution guard"

TMP_FALSE_POSITIVE_REPO=$(mktemp -d)
TMP_FALSE_POSITIVE_SPEC="$TMP_FALSE_POSITIVE_REPO/specs/001-false-positive"
mkdir -p "$TMP_FALSE_POSITIVE_SPEC"
cat > "$TMP_FALSE_POSITIVE_SPEC/tasks.md" << 'TASKS'
- [ ] T001 Keep working
TASKS

mkdir -p "$TMP_FALSE_POSITIVE_REPO/ok" "$TMP_FALSE_POSITIVE_REPO/fail"
FAKE_COPILOT_OK="$TMP_FALSE_POSITIVE_REPO/ok/copilot"
cat > "$FAKE_COPILOT_OK" << 'FAKECOPILOTOK'
#!/usr/bin/env bash
printf '%s\n' "The docs mention an unknown option, but this is normal model output."
exit 0
FAKECOPILOTOK
chmod +x "$FAKE_COPILOT_OK"

set +e
false_positive_output=$(cd "$TMP_FALSE_POSITIVE_REPO" && bash "$SOURCE_SCRIPT" --feature-name "001-false-positive" --tasks-path "$TMP_FALSE_POSITIVE_SPEC/tasks.md" --spec-dir "$TMP_FALSE_POSITIVE_SPEC" --max-iterations 1 --model "fake-model" --agent-cli "$FAKE_COPILOT_OK" 2>&1)
false_positive_exit=$?
set -e

assert_eq "matching output with zero exit reaches iteration limit" "1" "$false_positive_exit"
assert_true "matching output with zero exit is not fatal" grep -q "ITERATION LIMIT REACHED" <<< "$false_positive_output"
assert_false "matching output with zero exit does not report unavailable agent" grep -q "Agent command unavailable" <<< "$false_positive_output"

FAKE_COPILOT_FAIL="$TMP_FALSE_POSITIVE_REPO/fail/copilot"
cat > "$FAKE_COPILOT_FAIL" << 'FAKECOPILOTFAIL'
#!/usr/bin/env bash
printf '%s\n' "error: unknown option '--skills'"
exit 2
FAKECOPILOTFAIL
chmod +x "$FAKE_COPILOT_FAIL"

set +e
fatal_output=$(cd "$TMP_FALSE_POSITIVE_REPO" && bash "$SOURCE_SCRIPT" --feature-name "001-false-positive" --tasks-path "$TMP_FALSE_POSITIVE_SPEC/tasks.md" --spec-dir "$TMP_FALSE_POSITIVE_SPEC" --max-iterations 3 --model "fake-model" --agent-cli "$FAKE_COPILOT_FAIL" 2>&1)
fatal_exit=$?
set -e

assert_eq "matching output with nonzero exit fails fast" "1" "$fatal_exit"
assert_true "matching output with nonzero exit reports unavailable agent" grep -q "Agent command unavailable" <<< "$fatal_output"

rm -rf "$TMP_FALSE_POSITIVE_REPO"

#endregion

#region Tests: invoke_codex_iteration

section "invoke_codex_iteration"

TMP_CODEX_DIR=$(mktemp -d)
FAKE_CODEX="$TMP_CODEX_DIR/codex"
cat > "$FAKE_CODEX" << 'FAKECODEX'
#!/usr/bin/env bash
printf '%s\n' '{"type":"item.completed","item":{"type":"agent_message","text":"fake failure"}}'
exit 7
FAKECODEX
chmod +x "$FAKE_CODEX"

AGENT_CLI="$FAKE_CODEX"
VERBOSE=false
ITERATE_COMMAND_PATH="$TMP_CODEX_DIR/iterate.md"
printf '%s\n' "Fake iterate command" > "$ITERATE_COMMAND_PATH"

set +e
codex_output=$(invoke_codex_iteration "fake-model" 1 "$TMP_CODEX_DIR" 2>/dev/null)
codex_exit=$?
set -e

assert_eq "propagates codex exit code" "7" "$codex_exit"
assert_true "captures codex output" grep -q "fake failure" <<< "$codex_output"

rm -rf "$TMP_CODEX_DIR"

#endregion

#region Tests: invoke_claude_iteration

section "invoke_claude_iteration"

TMP_CLAUDE_DIR=$(mktemp -d)
FAKE_CLAUDE="$TMP_CLAUDE_DIR/claude"
cat > "$FAKE_CLAUDE" << 'FAKECLAUDE'
#!/usr/bin/env bash
# Echo args so we can assert the claude-specific flags are used
printf '%s\n' "ARGS: $*"
printf '%s\n' "fake claude failure"
exit 9
FAKECLAUDE
chmod +x "$FAKE_CLAUDE"

AGENT_CLI="$FAKE_CLAUDE"
VERBOSE=false
ITERATE_COMMAND_PATH="$TMP_CLAUDE_DIR/iterate.md"
printf '%s\n' "Fake iterate command" > "$ITERATE_COMMAND_PATH"

set +e
claude_output=$(invoke_claude_iteration "fake-model" 1 "$TMP_CLAUDE_DIR" 2>/dev/null)
claude_exit=$?
set -e

assert_eq "propagates claude exit code" "9" "$claude_exit"
assert_true "captures claude output" grep -q "fake claude failure" <<< "$claude_output"
assert_true "uses --dangerously-skip-permissions flag" grep -q -- "--dangerously-skip-permissions" <<< "$claude_output"
# Claude Code has no registered speckit.ralph.iterate agent, so --agent must NOT be passed
assert_false "does not pass --agent flag" grep -q -- "--agent" <<< "$claude_output"

rm -rf "$TMP_CLAUDE_DIR"

#endregion

#region Tests: OpenCode dispatch and lifecycle

section "OpenCode dispatch and lifecycle"
TMP_OPENCODE_ROOT=$(mktemp -d)
TMP_OPENCODE_DIR="$TMP_OPENCODE_ROOT/agent tools"
mkdir -p "$TMP_OPENCODE_DIR"
AGENT_CLI="$TMP_OPENCODE_DIR/opencode"
cat > "$AGENT_CLI" << 'FAKEOPENCODE'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$RALPH_TEST_ARGS"
cat > "$RALPH_TEST_STDIN"
printf '%s\n' invoked >> "$RALPH_TEST_CALLS"
printf '%s\n' 'fake OpenCode stdout'
printf '%s\n' 'fake OpenCode stderr' >&2
if [[ "${RALPH_TEST_EXIT:-0}" == 0 ]]; then
    printf '%s' '<promise>COMPLETE</promise>'
fi
exit "${RALPH_TEST_EXIT:-0}"
FAKEOPENCODE
chmod +x "$AGENT_CLI"
export RALPH_TEST_ARGS="$TMP_OPENCODE_ROOT/args"
export RALPH_TEST_STDIN="$TMP_OPENCODE_ROOT/stdin"
export RALPH_TEST_CALLS="$TMP_OPENCODE_ROOT/calls"
export RALPH_TEST_EXIT=0
VERBOSE=false
ITERATE_COMMAND_PATH="$REPO_ROOT/commands/iterate.md"
expected_prompt=$(build_iteration_prompt 7)
opencode_output=$(invoke_agent_iteration "provider/model-name" 7 "$TMP_OPENCODE_DIR" 2>"$TMP_OPENCODE_ROOT/stream")
opencode_exit=$?
expected_args=$(printf '%s\n' run --model provider/model-name --auto --dir "$TMP_OPENCODE_DIR")
assert_eq "OpenCode dispatch succeeds" "0" "$opencode_exit"
assert_eq "OpenCode forwards model and directory as separate arguments" "$expected_args" "$(cat "$RALPH_TEST_ARGS")"
assert_eq "OpenCode forwards complete multiline iteration prompt on stdin" "$expected_prompt" "$(cat "$RALPH_TEST_STDIN")"
assert_true "OpenCode captures stdout" grep -q 'fake OpenCode stdout' <<< "$opencode_output"
assert_true "OpenCode captures stderr" grep -q 'fake OpenCode stderr' <<< "$opencode_output"
assert_true "OpenCode streams output" grep -q 'fake OpenCode stdout' "$TMP_OPENCODE_ROOT/stream"
assert_true "OpenCode preserves completion without trailing newline" test_completion_signal "$opencode_output"
assert_false "OpenCode does not reuse sessions or Copilot flags" grep -Eq '^--(continue|session|attach|agent|yolo)$|^-p$' "$RALPH_TEST_ARGS"

RALPH_TEST_EXIT=17
set +e
opencode_output=$(invoke_agent_iteration "provider/missing-model" 8 "" 2>/dev/null)
opencode_exit=$?
set -e
assert_eq "OpenCode preserves failed CLI status" "17" "$opencode_exit"
assert_false "OpenCode omits unspecified directory" grep -q '^--dir$' "$RALPH_TEST_ARGS"

TMP_OPENCODE_SPEC="$TMP_OPENCODE_ROOT/repo/specs/test-feature"
mkdir -p "$TMP_OPENCODE_SPEC"
printf '%s\n' '- [ ] T001 Keep working' > "$TMP_OPENCODE_SPEC/tasks.md"
git -C "$TMP_OPENCODE_ROOT/repo" init -q
git -C "$TMP_OPENCODE_ROOT/repo" -c user.name=Test -c user.email=test@example.invalid add .
git -C "$TMP_OPENCODE_ROOT/repo" -c user.name=Test -c user.email=test@example.invalid commit -qm initial
: > "$RALPH_TEST_CALLS"
set +e
opencode_loop_output=$(cd "$TMP_OPENCODE_ROOT/repo" && bash "$SOURCE_SCRIPT" --feature-name test-feature --tasks-path "$TMP_OPENCODE_SPEC/tasks.md" --spec-dir "$TMP_OPENCODE_SPEC" --max-iterations 5 --model provider/model-name --agent-cli "$AGENT_CLI" 2>&1)
opencode_loop_exit=$?
set -e
assert_eq "OpenCode failures stop the full loop" "1" "$opencode_loop_exit"
if [[ $(wc -l < "$RALPH_TEST_CALLS") -ne 3 ]]; then
    printf '%s\n' "$opencode_loop_output"
fi
assert_eq "OpenCode trips circuit breaker after three failed calls" "3" "$(wc -l < "$RALPH_TEST_CALLS" | tr -d ' ')"
assert_true "OpenCode failure output survives in full loop" grep -q 'fake OpenCode stderr' <<< "$opencode_loop_output"
assert_eq "failed OpenCode completion does not advance tasks" "1" "$(get_incomplete_task_count "$TMP_OPENCODE_SPEC/tasks.md")"
unset RALPH_TEST_ARGS RALPH_TEST_STDIN RALPH_TEST_CALLS RALPH_TEST_EXIT
rm -rf "$TMP_OPENCODE_ROOT"

#endregion

#region Tests: Antigravity CLI (agy) dispatch and lifecycle

section "Antigravity CLI (agy) dispatch and lifecycle"
TMP_AGY_ROOT=$(mktemp -d)
TMP_AGY_DIR="$TMP_AGY_ROOT/agent tools"
mkdir -p "$TMP_AGY_DIR"
AGENT_CLI="$TMP_AGY_DIR/agy"
cat > "$AGENT_CLI" << 'FAKEAGY'
#!/usr/bin/env bash
printf '%s\n' "$#" > "$RALPH_TEST_ARGC"
printf '%s' "${2:-}" > "$RALPH_TEST_PROMPT"
printf '%s\n' "${1:-}" "${3:-}" "${4:-}" "${5:-}" > "$RALPH_TEST_FLAGS"
pwd > "$RALPH_TEST_CWD"
printf '%s\n' invoked >> "$RALPH_TEST_CALLS"
printf '%s\n' 'fake AGY stdout'
printf '%s\n' 'fake AGY stderr' >&2
if [[ "${RALPH_TEST_EXIT:-0}" == 0 ]]; then
    printf '%s' '<promise>COMPLETE</promise>'
fi
exit "${RALPH_TEST_EXIT:-0}"
FAKEAGY
chmod +x "$AGENT_CLI"
export RALPH_TEST_ARGC="$TMP_AGY_ROOT/argc"
export RALPH_TEST_PROMPT="$TMP_AGY_ROOT/prompt"
export RALPH_TEST_FLAGS="$TMP_AGY_ROOT/flags"
export RALPH_TEST_CWD="$TMP_AGY_ROOT/cwd"
export RALPH_TEST_CALLS="$TMP_AGY_ROOT/calls"
export RALPH_TEST_EXIT=0
VERBOSE=false
ITERATE_COMMAND_PATH="$REPO_ROOT/commands/iterate.md"
expected_prompt=$(build_iteration_prompt 7)
original_pwd=$(pwd)
expected_agy_cwd=$(cd "$TMP_AGY_DIR" && pwd)
agy_output=$(invoke_agent_iteration "gemini-4-neon-high" 7 "$TMP_AGY_DIR" 2>"$TMP_AGY_ROOT/stream")
agy_exit=$?
expected_flags=$(printf '%s\n' -p --model gemini-4-neon-high --dangerously-skip-permissions)
assert_eq "AGY dispatch succeeds" "0" "$agy_exit"
assert_eq "AGY passes exact argument count" "5" "$(cat "$RALPH_TEST_ARGC")"
assert_eq "AGY forwards print, model, and permission flags" "$expected_flags" "$(cat "$RALPH_TEST_FLAGS")"
assert_eq "AGY forwards complete multiline iteration prompt" "$expected_prompt" "$(cat "$RALPH_TEST_PROMPT")"
assert_eq "AGY runs in specified working directory" "$expected_agy_cwd" "$(cat "$RALPH_TEST_CWD")"
assert_eq "AGY restores caller working directory" "$original_pwd" "$(pwd)"
assert_true "AGY captures stdout" grep -q 'fake AGY stdout' <<< "$agy_output"
assert_true "AGY captures stderr" grep -q 'fake AGY stderr' <<< "$agy_output"
assert_true "AGY streams output" grep -q 'fake AGY stdout' "$TMP_AGY_ROOT/stream"
assert_true "AGY preserves completion without trailing newline" test_completion_signal "$agy_output"
assert_false "AGY does not reuse sessions or Copilot flags" grep -Eq '^--(continue|conversation|agent|yolo)$|^-c$' "$RALPH_TEST_FLAGS"

RALPH_TEST_EXIT=17
set +e
agy_output=$(invoke_agent_iteration "gemini-missing-model" 8 "" 2>/dev/null)
agy_exit=$?
set -e
assert_eq "AGY preserves failed CLI status" "17" "$agy_exit"
assert_eq "AGY keeps caller directory when work dir is empty" "$original_pwd" "$(cat "$RALPH_TEST_CWD")"

TMP_AGY_SPEC="$TMP_AGY_ROOT/repo/specs/test-feature"
mkdir -p "$TMP_AGY_SPEC"
printf '%s\n' '- [ ] T001 Keep working' > "$TMP_AGY_SPEC/tasks.md"
git -C "$TMP_AGY_ROOT/repo" init -q
git -C "$TMP_AGY_ROOT/repo" -c user.name=Test -c user.email=test@example.invalid add .
git -C "$TMP_AGY_ROOT/repo" -c user.name=Test -c user.email=test@example.invalid commit -qm initial
: > "$RALPH_TEST_CALLS"
set +e
agy_loop_output=$(cd "$TMP_AGY_ROOT/repo" && bash "$SOURCE_SCRIPT" --feature-name test-feature --tasks-path "$TMP_AGY_SPEC/tasks.md" --spec-dir "$TMP_AGY_SPEC" --max-iterations 5 --model gemini-4-neon-high --agent-cli "$AGENT_CLI" 2>&1)
agy_loop_exit=$?
set -e
assert_eq "AGY failures stop the full loop" "1" "$agy_loop_exit"
if [[ $(wc -l < "$RALPH_TEST_CALLS") -ne 3 ]]; then
    printf '%s\n' "$agy_loop_output"
fi
assert_eq "AGY trips circuit breaker after three failed calls" "3" "$(wc -l < "$RALPH_TEST_CALLS" | tr -d ' ')"
assert_true "AGY failure output survives in full loop" grep -q 'fake AGY stderr' <<< "$agy_loop_output"
assert_eq "failed AGY completion does not advance tasks" "1" "$(get_incomplete_task_count "$TMP_AGY_SPEC/tasks.md")"
unset RALPH_TEST_ARGC RALPH_TEST_PROMPT RALPH_TEST_FLAGS RALPH_TEST_CWD RALPH_TEST_CALLS RALPH_TEST_EXIT
rm -rf "$TMP_AGY_ROOT"

#endregion

#region Tests: initialize_progress_file

section "initialize_progress_file"

TMP_PROGRESS=$(mktemp -d)

# Creates file when missing
PROGRESS_FILE="$TMP_PROGRESS/progress.md"
initialize_progress_file "$PROGRESS_FILE" "test-feature" >/dev/null 2>&1
assert_true "creates progress file" test -f "$PROGRESS_FILE"

# File contains expected audit-only header content
assert_true "contains feature name" grep -q "Feature: test-feature" "$PROGRESS_FILE"
assert_false "does not initialize durable codebase patterns in audit log" grep -q "## Codebase Patterns" "$PROGRESS_FILE"

# Doesn't overwrite existing file
printf '%s\n' "custom content" > "$PROGRESS_FILE"
initialize_progress_file "$PROGRESS_FILE" "other-feature" >/dev/null 2>&1
content=$(cat "$PROGRESS_FILE")
assert_eq "does not overwrite existing file" "custom content" "$content"

rm -rf "$TMP_PROGRESS"

#endregion

#region Tests: commit policy — US1 legacy and no-config scenarios (T007)

section "commit policy — US1 legacy and no-config scenarios"

# T007-1: no-config resolves to legacy style and default scope
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
assert_eq "no-config resolves to legacy style" "legacy" "$COMMIT_POLICY_STYLE"
assert_eq "no-config scope defaults to ralph" "ralph" "$COMMIT_POLICY_SCOPE"

# T007-2: explicit legacy config resolves to legacy style
CONFIG_COMMIT_STYLE="legacy" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
assert_eq "explicit legacy resolves to legacy style" "legacy" "$COMMIT_POLICY_STYLE"

# T007-3: no-config legacy commit subject matches exact contract format
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-001 Keep existing behavior" "main")
assert_eq "no-config legacy subject matches exact format" \
    "feat(my-feature): US-001 Keep existing behavior" "$result"

# T007-4: explicit legacy config commit subject matches exact contract format
CONFIG_COMMIT_STYLE="legacy" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-001 Keep existing behavior" "main")
assert_eq "explicit legacy subject matches exact format" \
    "feat(my-feature): US-001 Keep existing behavior" "$result"

# T007-5: load legacy config fixture sets commit style
TMP_LEGACY_REPO=$(mktemp -d)
mkdir -p "$TMP_LEGACY_REPO/.specify/extensions/ralph"
cp "$FIXTURE_DIR/ralph-config-legacy.yml" "$TMP_LEGACY_REPO/.specify/extensions/ralph/ralph-config.yml"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
load_ralph_config "$TMP_LEGACY_REPO"
assert_eq "legacy fixture sets commit style" "legacy" "$CONFIG_COMMIT_STYLE"
rm -rf "$TMP_LEGACY_REPO"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""

# T007-6: iteration prompt includes resolved commit policy when COMMIT_POLICY_STYLE is set
# This test fails before T009 (which wires the policy into build_iteration_prompt).
COMMIT_POLICY_STYLE="legacy"
COMMIT_POLICY_SCOPE="ralph"
COMMIT_POLICY_ISSUE=""
TMP_POLICY_PROMPT=$(mktemp -d)
old_iterate_path="$ITERATE_COMMAND_PATH"
ITERATE_COMMAND_PATH="$TMP_POLICY_PROMPT/iterate.md"
printf '%s\n' "Fake iterate command." > "$ITERATE_COMMAND_PATH"
policy_prompt=$(build_iteration_prompt 1)
ITERATE_COMMAND_PATH="$old_iterate_path"
rm -rf "$TMP_POLICY_PROMPT"
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
assert_true "prompt includes resolved commit policy section" \
    grep -q "Resolved Commit Policy" <<< "$policy_prompt"
assert_true "prompt includes legacy style in policy section" \
    grep -q "legacy" <<< "$policy_prompt"

#endregion

#region Tests: commit policy — US2 conventional, default-scope, and invalid-style scenarios (T012)

section "commit policy — US2 conventional, default-scope, and invalid-style scenarios"

# T012-1: explicit-scope conventional commit subject matches exact contract format
CONFIG_COMMIT_STYLE="conventional" ; CONFIG_COMMIT_SCOPE="myapp" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-002 Opt in to conventional commits" "069-ctx-list-filter")
assert_eq "explicit-scope conventional subject matches exact format" \
    "feat(myapp): US-002 Opt in to conventional commits" "$result"

# T012-2: default-scope conventional commit produces feat(ralph): ... when no scope configured
CONFIG_COMMIT_STYLE="conventional" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-002 Opt in to conventional commits" "main")
assert_eq "default-scope conventional subject uses ralph scope" \
    "feat(ralph): US-002 Opt in to conventional commits" "$result"

# T012-3: resolve_commit_policy fails for unsupported explicit style
CONFIG_COMMIT_STYLE="squash" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
assert_false "unsupported explicit style causes resolve failure" resolve_commit_policy
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""

# T012-4: invalid-style preflight error is reported to stderr
CONFIG_COMMIT_STYLE="squash" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
set +e
err_output=$(resolve_commit_policy 2>&1)
set -e
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
assert_true "unsupported style reports commit-policy-invalid to stderr" \
    grep -q "commit-policy-invalid" <<< "$err_output"

# T012-5: load conventional config fixture sets commit style and scope
TMP_CONV_REPO=$(mktemp -d)
mkdir -p "$TMP_CONV_REPO/.specify/extensions/ralph"
cp "$FIXTURE_DIR/ralph-config-conventional.yml" "$TMP_CONV_REPO/.specify/extensions/ralph/ralph-config.yml"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
load_ralph_config "$TMP_CONV_REPO"
assert_eq "conventional fixture sets commit style" "conventional" "$CONFIG_COMMIT_STYLE"
assert_eq "conventional fixture sets commit scope" "myapp" "$CONFIG_COMMIT_SCOPE"
rm -rf "$TMP_CONV_REPO"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""

# T012-6: load invalid-style config fixture sets unsupported style value
TMP_INVALID_REPO=$(mktemp -d)
mkdir -p "$TMP_INVALID_REPO/.specify/extensions/ralph"
cp "$FIXTURE_DIR/ralph-config-invalid.yml" "$TMP_INVALID_REPO/.specify/extensions/ralph/ralph-config.yml"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
load_ralph_config "$TMP_INVALID_REPO"
assert_eq "invalid fixture sets unsupported commit style" "squash" "$CONFIG_COMMIT_STYLE"
rm -rf "$TMP_INVALID_REPO"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""

# T012-7: ralph-loop exits non-zero with commit-policy-invalid when invalid style config is present
TMP_INVALID_LOOP=$(mktemp -d)
TMP_INVALID_SPEC="$TMP_INVALID_LOOP/specs/test-feature"
mkdir -p "$TMP_INVALID_SPEC" "$TMP_INVALID_LOOP/.specify/extensions/ralph"
cp "$FIXTURE_DIR/ralph-config-invalid.yml" "$TMP_INVALID_LOOP/.specify/extensions/ralph/ralph-config.yml"
printf '%s\n' '- [ ] T001 Work to do' > "$TMP_INVALID_SPEC/tasks.md"
git -C "$TMP_INVALID_LOOP" init -q
git -C "$TMP_INVALID_LOOP" config user.name "Ralph Test"
git -C "$TMP_INVALID_LOOP" config user.email "ralph@example.test"
set +e
invalid_output=$(cd "$TMP_INVALID_LOOP" && bash "$SOURCE_SCRIPT" \
    --feature-name "test-feature" \
    --tasks-path "$TMP_INVALID_SPEC/tasks.md" \
    --spec-dir "$TMP_INVALID_SPEC" \
    --max-iterations 1 \
    --model "fake-model" 2>&1)
invalid_exit=$?
set -e
assert_eq "invalid style config causes non-zero exit" "1" "$invalid_exit"
assert_true "invalid style config reports commit-policy-invalid" \
    grep -q "commit-policy-invalid" <<< "$invalid_output"
rm -rf "$TMP_INVALID_LOOP"

#endregion

#region Tests: commit policy — Phase 7 invalid top-level config rejection scenarios (T030)

section "commit policy — Phase 7 invalid top-level config rejection scenarios"

# T030-1: load_ralph_config sets CONFIG_COMMIT_FLATTENED when top-level commit-policy keys are present
TMP_FLAT_REPO=$(mktemp -d)
mkdir -p "$TMP_FLAT_REPO/.specify/extensions/ralph"
cp "$FIXTURE_DIR/ralph-config-invalid-flat.yml" "$TMP_FLAT_REPO/.specify/extensions/ralph/ralph-config.yml"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="" ; CONFIG_COMMIT_FLATTENED=false
load_ralph_config "$TMP_FLAT_REPO"
assert_true "flattened config fixture sets CONFIG_COMMIT_FLATTENED=true" \
    test "$CONFIG_COMMIT_FLATTENED" = "true"
rm -rf "$TMP_FLAT_REPO"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="" ; CONFIG_COMMIT_FLATTENED=false

TMP_BARE_REPO=$(mktemp -d)
mkdir -p "$TMP_BARE_REPO/.specify/extensions/ralph"
cp "$FIXTURE_DIR/ralph-config-invalid-bare.yml" "$TMP_BARE_REPO/.specify/extensions/ralph/ralph-config.yml"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="" ; CONFIG_COMMIT_FLATTENED=false
load_ralph_config "$TMP_BARE_REPO"
assert_true "bare top-level config fixture sets CONFIG_COMMIT_FLATTENED=true" \
    test "$CONFIG_COMMIT_FLATTENED" = "true"
rm -rf "$TMP_BARE_REPO"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="" ; CONFIG_COMMIT_FLATTENED=false

# T030-2: resolve_commit_policy fails when CONFIG_COMMIT_FLATTENED is true
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="" ; CONFIG_COMMIT_FLATTENED=true
assert_false "flattened config causes resolve_commit_policy to fail" resolve_commit_policy
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="" ; CONFIG_COMMIT_FLATTENED=false

# T030-3: resolve_commit_policy reports commit-policy-invalid to stderr for flattened config
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="" ; CONFIG_COMMIT_FLATTENED=true
set +e
flat_err_output=$(resolve_commit_policy 2>&1)
set -e
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="" ; CONFIG_COMMIT_FLATTENED=false
assert_true "flattened config reports commit-policy-invalid to stderr" \
    grep -q "commit-policy-invalid" <<< "$flat_err_output"

# T030-4: ralph-loop exits non-zero with commit-policy-invalid when flattened config is present
TMP_FLAT_LOOP=$(mktemp -d)
TMP_FLAT_SPEC="$TMP_FLAT_LOOP/specs/test-feature"
mkdir -p "$TMP_FLAT_SPEC" "$TMP_FLAT_LOOP/.specify/extensions/ralph"
cp "$FIXTURE_DIR/ralph-config-invalid-flat.yml" "$TMP_FLAT_LOOP/.specify/extensions/ralph/ralph-config.yml"
printf '%s\n' '- [ ] T001 Work to do' > "$TMP_FLAT_SPEC/tasks.md"
git -C "$TMP_FLAT_LOOP" init -q
git -C "$TMP_FLAT_LOOP" config user.name "Ralph Test"
git -C "$TMP_FLAT_LOOP" config user.email "ralph@example.test"
set +e
flat_loop_output=$(cd "$TMP_FLAT_LOOP" && bash "$SOURCE_SCRIPT" \
    --feature-name "test-feature" \
    --tasks-path "$TMP_FLAT_SPEC/tasks.md" \
    --spec-dir "$TMP_FLAT_SPEC" \
    --max-iterations 1 \
    --model "fake-model" 2>&1)
flat_loop_exit=$?
set -e
assert_eq "flattened config causes non-zero exit" "1" "$flat_loop_exit"
assert_true "flattened config reports commit-policy-invalid" \
    grep -q "commit-policy-invalid" <<< "$flat_loop_output"
rm -rf "$TMP_FLAT_LOOP"

TMP_BARE_LOOP=$(mktemp -d)
TMP_BARE_SPEC="$TMP_BARE_LOOP/specs/test-feature"
mkdir -p "$TMP_BARE_SPEC" "$TMP_BARE_LOOP/.specify/extensions/ralph"
cp "$FIXTURE_DIR/ralph-config-invalid-bare.yml" "$TMP_BARE_LOOP/.specify/extensions/ralph/ralph-config.yml"
printf '%s\n' '- [ ] T001 Work to do' > "$TMP_BARE_SPEC/tasks.md"
git -C "$TMP_BARE_LOOP" init -q
git -C "$TMP_BARE_LOOP" config user.name "Ralph Test"
git -C "$TMP_BARE_LOOP" config user.email "ralph@example.test"
set +e
bare_loop_output=$(cd "$TMP_BARE_LOOP" && bash "$SOURCE_SCRIPT" \
    --feature-name "test-feature" \
    --tasks-path "$TMP_BARE_SPEC/tasks.md" \
    --spec-dir "$TMP_BARE_SPEC" \
    --max-iterations 1 \
    --model "fake-model" 2>&1)
bare_loop_exit=$?
set -e
assert_eq "bare top-level config causes non-zero exit" "1" "$bare_loop_exit"
assert_true "bare top-level config reports commit-policy-invalid" \
    grep -q "commit-policy-invalid" <<< "$bare_loop_output"
rm -rf "$TMP_BARE_LOOP"

# T030-5: valid nested commit: block still works correctly after invalid top-level detection logic
CONFIG_COMMIT_STYLE="conventional" ; CONFIG_COMMIT_SCOPE="myapp" ; CONFIG_COMMIT_ISSUE="" ; CONFIG_COMMIT_FLATTENED=false
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US valid nested config" "main")
assert_eq "valid nested config still builds correct subject" \
    "feat(myapp): US valid nested config" "$result"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="" ; CONFIG_COMMIT_FLATTENED=false

#endregion

#region Tests: commit policy — US3 issue auto-linking scenarios (T018)

section "commit policy — US3 issue auto-linking scenarios"

# T018-1: infer_issue_number returns base-10 number for numeric-prefix branch
result=$(infer_issue_number "069-ctx-list-filter")
assert_eq "numeric-prefix branch infers issue number" "69" "$result"

# T018-2: infer_issue_number returns empty for no-prefix branch
result=$(infer_issue_number "main")
assert_eq "no-prefix branch returns empty issue number" "" "$result"

# T018-3: infer_issue_number returns empty for non-numeric prefix branch
result=$(infer_issue_number "feature-add-login")
assert_eq "non-numeric prefix branch returns empty issue number" "" "$result"

# T018-4: issue:auto on numeric-prefix branch appends #N suffix (legacy style)
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="auto"
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-003 Link commits to issue" "069-ctx-list-filter")
assert_eq "legacy+issue:auto on numeric-prefix branch appends suffix" \
    "feat(my-feature): US-003 Link commits to issue #69" "$result"

# T018-5: issue:auto on no-prefix branch omits suffix (legacy style)
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="auto"
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-003 Link commits to issue" "main")
assert_eq "legacy+issue:auto on no-prefix branch omits suffix" \
    "feat(my-feature): US-003 Link commits to issue" "$result"

# T018-6: issue:auto on numeric-prefix branch appends #N suffix (conventional style)
CONFIG_COMMIT_STYLE="conventional" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="auto"
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-003 Link commits to issue" "069-ctx-list-filter")
assert_eq "conventional+issue:auto on numeric-prefix branch appends suffix" \
    "feat(ralph): US-003 Link commits to issue #69" "$result"

# T018-7: issue:auto on no-prefix branch omits suffix (conventional style)
CONFIG_COMMIT_STYLE="conventional" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE="auto"
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-003 Link commits to issue" "main")
assert_eq "conventional+issue:auto on no-prefix branch omits suffix" \
    "feat(ralph): US-003 Link commits to issue" "$result"

# T018-8: load conventional config fixture sets issue auto field
TMP_CONV_ISSUE_REPO=$(mktemp -d)
mkdir -p "$TMP_CONV_ISSUE_REPO/.specify/extensions/ralph"
cp "$FIXTURE_DIR/ralph-config-conventional.yml" "$TMP_CONV_ISSUE_REPO/.specify/extensions/ralph/ralph-config.yml"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
load_ralph_config "$TMP_CONV_ISSUE_REPO"
assert_eq "conventional fixture sets issue auto" "auto" "$CONFIG_COMMIT_ISSUE"
rm -rf "$TMP_CONV_ISSUE_REPO"
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""

# T018-9: issue not set means no suffix (issue policy disabled)
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-003 Link commits to issue" "069-ctx-list-filter")
assert_eq "no-issue-config on numeric-prefix branch omits suffix" \
    "feat(my-feature): US-003 Link commits to issue" "$result"

#endregion

#region Tests: commit policy — Phase 8 conventional commit-summary quality scenarios (T035)

section "commit policy — Phase 8 conventional commit-summary quality scenarios"

# T035-1: conventional commit with explicit commit_summary omits planning labels
CONFIG_COMMIT_STYLE="conventional" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-001 Keep existing behavior" "main" "preserve legacy commit behavior by default")
assert_eq "conventional+summary: commit summary replaces planning title" \
    "feat(ralph): preserve legacy commit behavior by default" "$result"

# T035-2: conventional commit with commit_summary does not contain US- prefix
result=$(build_commit_subject "my-feature" "US-003 Phase 2 Link commits to issue" "main" "add issue auto-link suffix to commit subject")
assert_false "conventional+summary: US- label absent from subject" \
    grep -q "US-" <<< "$result"

# T035-3: conventional commit with commit_summary does not contain Phase label
result=$(build_commit_subject "my-feature" "Phase 6 Polish & Validation" "main" "update readme and template for polish phase")
assert_false "conventional+summary: Phase label absent from subject" \
    grep -q "Phase " <<< "$result"

assert_false "subject validator rejects bare US planning label" \
    validate_commit_subject "feat(ralph): US1 Complete work" "my-feature" "main" "test-commit"
assert_false "subject validator rejects hyphenated US planning label" \
    validate_commit_subject "feat(ralph): US-001 Complete work" "my-feature" "main" "test-commit"
CONFIG_COMMIT_ISSUE="auto"
resolve_commit_policy
assert_false "subject validator rejects issue suffix when no issue is inferred" \
    validate_commit_subject "feat(ralph): complete work #999" "my-feature" "main" "test-commit"
CONFIG_COMMIT_ISSUE=""
resolve_commit_policy

# T035-4: legacy commit with planning labels is preserved exactly (US- must appear)
CONFIG_COMMIT_STYLE="" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-001 Keep existing behavior" "main" "ignored summary")
assert_eq "legacy: work-unit title preserved exactly (summary ignored)" \
    "feat(my-feature): US-001 Keep existing behavior" "$result"

# T035-5: legacy commit with Phase label is preserved exactly
result=$(build_commit_subject "my-feature" "Phase 6 Polish" "main" "ignored summary")
assert_eq "legacy: Phase label in title preserved exactly (summary ignored)" \
    "feat(my-feature): Phase 6 Polish" "$result"

# T035-6: conventional commit falls back to work_unit_title when no commit_summary given
CONFIG_COMMIT_STYLE="conventional" ; CONFIG_COMMIT_SCOPE="" ; CONFIG_COMMIT_ISSUE=""
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-002 Opt in to conventional commits" "main")
assert_eq "conventional+no-summary: falls back to work-unit title" \
    "feat(ralph): US-002 Opt in to conventional commits" "$result"

# T035-7: conventional+explicit scope+commit_summary+issue:auto
CONFIG_COMMIT_STYLE="conventional" ; CONFIG_COMMIT_SCOPE="myapp" ; CONFIG_COMMIT_ISSUE="auto"
COMMIT_POLICY_STYLE="" ; COMMIT_POLICY_SCOPE="" ; COMMIT_POLICY_ISSUE=""
resolve_commit_policy
result=$(build_commit_subject "my-feature" "US-002 Phase 4 Add conventional commits" "069-ctx-list-filter" "add opt-in conventional commit formatting")
assert_eq "conventional+scope+summary+issue: clean subject with scope, summary, and issue" \
    "feat(myapp): add opt-in conventional commit formatting #69" "$result"

#endregion

#region Tests: selection contract and no-progress circuit breaker

section "phase-aware selection prompt contract"

# Selection is delegated to the iteration command, not a shell Markdown scheduler.
# Guard the delivered instructions; mock loop tests below validate accepted work units.
ITERATE_COMMAND_PATH="$REPO_ROOT/commands/iterate.md"
selection_prompt=$(build_iteration_prompt 1)
assert_true "selection includes unlabelled prerequisite and final phases" grep -Fq 'Setup, Foundational, and final Polish/Cross-Cutting tasks without `[USn]` labels are eligible work' <<< "$selection_prompt"
assert_true "selection respects phase and explicit task dependencies" grep -Fq 'Respect declared phase dependencies and explicit task dependencies' <<< "$selection_prompt"
assert_true "selection uses document order among eligible tasks" grep -Fq 'use phase/task document order to break ties among eligible tasks' <<< "$selection_prompt"
assert_true "blocked prerequisites prohibit dependent work" grep -Fq 'A blocked prerequisite prevents dependent work' <<< "$selection_prompt"
assert_true "later independent work requires declared permission" grep -Fq 'Independent later work may proceed only when declared dependencies permit it' <<< "$selection_prompt"
assert_true "missing labels do not imply independence" grep -Fq 'missing story labels or `[P]` markers alone do not establish independence' <<< "$selection_prompt"
assert_true "selection keeps story and phase boundaries separate" grep -Fq 'Never mix story and non-story work, span multiple non-story phases, or work on more than one user story' <<< "$selection_prompt"
assert_true "no ready work leaves task state unchanged" grep -Fq 'If no unfinished work is dependency-ready' <<< "$selection_prompt"
assert_true "authorized prerequisites need no additional permission" grep -Fq 'request additional permission for prerequisite work already authorized' <<< "$selection_prompt"
assert_false "selection no longer filters to story sections" grep -Fq 'Find the FIRST user story section' <<< "$selection_prompt"
ITERATE_COMMAND_PATH="$REPO_ROOT/nonexistent-iterate-command.md"
fallback_prompt=$(build_iteration_prompt 1)
assert_true "fallback selects earliest dependency-ready work" grep -Fq 'earliest unfinished, dependency-ready work unit' <<< "$fallback_prompt"
assert_true "fallback includes unlabelled phases" grep -Fq 'Support unlabelled Setup, Foundational, and final Polish/Cross-Cutting tasks' <<< "$fallback_prompt"
assert_true "fallback limits one story or non-story phase" grep -Fq 'one user story OR one non-story phase; never mix them' <<< "$fallback_prompt"
assert_true "fallback preserves explicit dependency ordering" grep -Fq 'respecting declared phase and task dependencies and using document order' <<< "$fallback_prompt"
assert_true "fallback permits validated partial commits" grep -Fq 'a whole story is not required' <<< "$fallback_prompt"
assert_false "fallback no longer requires whole-story commits" grep -Fq 'commit only when the current user story is complete' <<< "$fallback_prompt"
ITERATE_COMMAND_PATH="$REPO_ROOT/commands/iterate.md"

section "no-progress full-loop regression"

TMP_NO_PROGRESS=$(mktemp -d)
mkdir -p "$TMP_NO_PROGRESS/agent"
cp "$FIXTURE_DIR/no-progress-agent.sh" "$TMP_NO_PROGRESS/agent/copilot"
chmod +x "$TMP_NO_PROGRESS/agent/copilot"
for scenario in noop memory mixed add-only reset expansion equal-expansion repair-stuck repair-reset repair-final-stuck repair-final-success limit threshold-limit fatal-third false-token-third; do
    scenario_repo="$TMP_NO_PROGRESS/$scenario"
    scenario_spec="$scenario_repo/specs/test-feature"
    scenario_calls="$TMP_NO_PROGRESS/$scenario.calls"
    mkdir -p "$scenario_spec"
    cp "$FIXTURE_DIR/tasks-phased.md" "$scenario_spec/tasks.md"
    cp "$FIXTURE_DIR/ralph-memory-valid-active.md" "$scenario_spec/ralph-memory.md"
    printf '%s\n' '# Ralph Progress Log' > "$scenario_spec/progress.md"
    printf '%s\n' baseline > "$scenario_repo/work.txt"
    case "$scenario" in
        repair-*)
            mkdir -p "$scenario_repo/.specify/extensions/ralph"
            printf '%s\n' 'commit:' '  style: conventional' '  scope: ralph' > "$scenario_repo/.specify/extensions/ralph/ralph-config.yml"
            ;;
    esac
    case "$scenario" in
        repair-final-*)
            sed -i.bak '/T006/!s/^- \[ \]/- [x]/' "$scenario_spec/tasks.md"
            rm -f "$scenario_spec/tasks.md.bak"
            ;;
    esac
    git -C "$scenario_repo" init -q
    git -C "$scenario_repo" config user.name 'Ralph Test'
    git -C "$scenario_repo" config user.email 'ralph@example.test'
    git -C "$scenario_repo" add .
    git -C "$scenario_repo" commit -qm 'test: baseline'
    scenario_head=$(git -C "$scenario_repo" rev-parse HEAD)
    scenario_limit=9
    scenario_mode="$scenario"
    expected_calls=3
    expected_exit=1
    expected_diagnostic='no-progress: 3 consecutive iterations'
    expected_completed=0
    case "$scenario" in
        add-only) expected_calls=1; expected_diagnostic='failed-iteration-task-state:' ;;
        reset|expansion|equal-expansion|repair-reset) expected_calls=6; expected_completed=1 ;;
        repair-final-success) expected_calls=3; expected_exit=0; expected_diagnostic='COMPLETED'; expected_completed=1 ;;
        threshold-limit) scenario_mode=noop; scenario_limit=3 ;;
        fatal-third) expected_diagnostic='failed-iteration-task-state:' ;;
        false-token-third) expected_diagnostic='tasks-incomplete:' ;;
        limit) scenario_mode=noop; scenario_limit=2; expected_calls=2; expected_diagnostic='ITERATION LIMIT REACHED' ;;
    esac
    if scenario_output=$(cd "$scenario_repo" && RALPH_TEST_MODE="$scenario_mode" RALPH_TEST_CALLS="$scenario_calls" RALPH_TEST_SPEC="$scenario_spec" RALPH_TEST_COMPLETE_MEMORY="$FIXTURE_DIR/ralph-memory-valid-complete.md" bash "$SOURCE_SCRIPT" --feature-name test-feature --tasks-path "$scenario_spec/tasks.md" --spec-dir "$scenario_spec" --max-iterations "$scenario_limit" --model fake-model --agent-cli "$TMP_NO_PROGRESS/agent/copilot" 2>&1); then
        scenario_exit=0
    else
        scenario_exit=$?
    fi
    assert_eq "$scenario exits with expected result" "$expected_exit" "$scenario_exit"
    assert_eq "$scenario launches exactly the expected iterations" "$expected_calls" "$(wc -l < "$scenario_calls" | tr -d ' ')"
    assert_true "$scenario reports actual iteration count" grep -Fq "Iterations run: $expected_calls" <<< "$scenario_output"
    assert_true "$scenario reports expected termination" grep -Fq "$expected_diagnostic" <<< "$scenario_output"
    assert_true "$scenario counts accepted completed tasks exactly once" grep -Fq "Tasks completed: $expected_completed" <<< "$scenario_output"
    case "$scenario" in
        noop|memory|mixed|reset|expansion|equal-expansion|repair-stuck|repair-reset)
            assert_true "$scenario reports remaining task IDs" grep -Fq 'T006 Review integrated behavior' <<< "$scenario_output"
            assert_true "$scenario includes available blocker output" grep -Fq 'Blocker: required input unavailable.' <<< "$scenario_output"
            ;;
    esac
    case "$scenario" in
        noop|memory|mixed|limit)
            assert_eq "$scenario preserves HEAD" "$scenario_head" "$(git -C "$scenario_repo" rev-parse HEAD)"
            assert_eq "$scenario preserves task bytes" "$(cat "$FIXTURE_DIR/tasks-phased.md")" "$(cat "$scenario_spec/tasks.md")"
            ;;
    esac
    case "$scenario" in
        memory)
            assert_true "no-progress includes retained handoff" grep -Fq 'Blocker retained in handoff.' <<< "$scenario_output"
            assert_true "no-progress includes retained audit" grep -Fq 'Blocked attempt retained in audit.' <<< "$scenario_output"
            ;;
        expansion|equal-expansion)
            added=1; remaining=6
            if [[ "$scenario" == expansion ]]; then added=2; remaining=7; fi
            assert_true "$scenario reports accepted expansion" grep -Fq "Task expansion accepted: $added" <<< "$scenario_output"
            assert_true "$scenario preserves expanded remaining work" grep -Fq "Tasks remaining: $remaining" <<< "$scenario_output"
            ;;
        repair-final-stuck)
            assert_true "task-zero repair still hits no-progress limit" grep -Fq 'Tasks remaining: 0' <<< "$scenario_output"
            ;;
        fatal-third|false-token-third)
            assert_false "$scenario keeps fatal diagnostics ahead of no-progress reporting" grep -Fq 'no-progress:' <<< "$scenario_output"
            ;;
    esac
done
rm -rf "$TMP_NO_PROGRESS"

#endregion

#region Summary

echo ""
echo -e "\033[36m══════════════════════════════════\033[0m"
echo -e "\033[36m  Bash Regression Test Summary\033[0m"
echo -e "\033[36m══════════════════════════════════\033[0m"
echo -e "  Total:  $TESTS_RUN"
echo -e "  Passed: \033[32m$TESTS_PASSED\033[0m"
echo -e "  Failed: \033[31m$TESTS_FAILED\033[0m"

if [[ $TESTS_FAILED -gt 0 ]]; then
    echo ""
    echo -e "\033[31mFailed tests:\033[0m"
    for f in "${FAILURES[@]}"; do
        printf '  - %s\n' "$f"
    done
    exit 1
fi

echo ""
echo -e "\033[32mAll tests passed.\033[0m"
exit 0

#endregion
