#include "aux_computer_use.h"
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static uint32_t positive_id(const char *value, uint32_t max) {
    if (!*value || strspn(value, "0123456789") != strlen(value)) return 0;
    char *end = NULL;
    errno = 0;
    unsigned long raw = strtoul(value, &end, 10);
    if (errno || *end || raw > max) return 0;
    return (uint32_t)raw;
}

int main(int argc, char **argv) {
    auxcu_session *session = NULL;
    char *json = NULL;
    auxcu_status status;
    if (auxcu_v1_abi_version() != 1) return 1;
    if (argc == 1) {
        /* Exercise error paths without contacting a running application. */
        if (auxcu_v1_create(0, 0, 0, &session) != AUXCU_INVALID_ARGUMENT || session) return 1;
        if (auxcu_v1_snapshot(NULL, 1, &json) != AUXCU_INVALID_ARGUMENT || json) return 1;
        if (auxcu_v1_perform(NULL, NULL, AUXCU_PRESS, NULL) != AUXCU_INVALID_ARGUMENT) return 1;
        if (positive_id("-1", UINT32_MAX) || positive_id("4294967296", UINT32_MAX)) return 1;
        if (positive_id("42", INT32_MAX) != 42) return 1;
        puts("C ABI 1 offline checks passed.");
        return 0;
    }
    if (argc == 2 && !strcmp(argv[1], "--list")) {
        status = auxcu_v1_windows(&json);
    } else if (argc == 4 && !strcmp(argv[1], "--inspect")) {
        int32_t pid = (int32_t)positive_id(argv[2], INT32_MAX);
        uint32_t window = positive_id(argv[3], UINT32_MAX);
        status = auxcu_v1_create(pid, window, 0, &session);
        if (status == AUXCU_OK) {
            status = auxcu_v1_snapshot(session, 2000, &json);
            auxcu_v1_destroy(session);
        }
    } else {
        fputs("inspect [--list | --inspect PID WINDOW_ID]\n", stderr);
        return 2;
    }
    if (status != AUXCU_OK) {
        fprintf(stderr, "Inspection failed with status %d\n", status);
        return 1;
    }
    puts(json);
    auxcu_v1_free(json);
    return 0;
}
