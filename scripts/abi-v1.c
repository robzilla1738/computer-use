// Freeze the original C types and values even if the implementation and
// header change together. Extend the checks for new, additive API.
#include "aux_computer_use.h"

#define CHECK_TYPE(name, type) _Static_assert(_Generic(&(name), type: 1, default: 0), #name)
#define CHECK_VALUE(name, value) _Static_assert((name) == (value), #name)

CHECK_TYPE(auxcu_v1_abi_version, uint32_t (*)(void));
CHECK_TYPE(auxcu_v1_permissions, uint32_t (*)(void));
CHECK_TYPE(auxcu_v1_windows, int32_t (*)(char **));
CHECK_TYPE(auxcu_v1_free, void (*)(char *));
CHECK_TYPE(auxcu_v1_create, int32_t (*)(int32_t, uint32_t, uint32_t, auxcu_session **));
CHECK_TYPE(auxcu_v1_snapshot, int32_t (*)(auxcu_session *, uint32_t, char **));
CHECK_TYPE(auxcu_v1_perform, int32_t (*)(auxcu_session *, const char *, uint32_t, const char *));
CHECK_TYPE(auxcu_v1_cancel, void (*)(auxcu_session *));
CHECK_TYPE(auxcu_v1_close, void (*)(auxcu_session *));
CHECK_TYPE(auxcu_v1_destroy, void (*)(auxcu_session *));

CHECK_VALUE(AUXCU_OK, 0);
CHECK_VALUE(AUXCU_INVALID_ARGUMENT, 1);
CHECK_VALUE(AUXCU_ACCESSIBILITY_REQUIRED, 2);
CHECK_VALUE(AUXCU_STALE_WINDOW, 3);
CHECK_VALUE(AUXCU_STALE_CONTROL, 4);
CHECK_VALUE(AUXCU_ACTION_DENIED, 5);
CHECK_VALUE(AUXCU_ACTION_UNAVAILABLE, 6);
CHECK_VALUE(AUXCU_SECURE_INPUT, 7);
CHECK_VALUE(AUXCU_DISPATCH_FAILED, 8);
CHECK_VALUE(AUXCU_CANCELLED, 9);
CHECK_VALUE(AUXCU_CLOSED, 10);
CHECK_VALUE(AUXCU_SCREEN_RECORDING_REQUIRED, 11);
CHECK_VALUE(AUXCU_CAPTURE_FAILED, 12);
CHECK_VALUE(AUXCU_ENCODING_FAILED, 13);

CHECK_VALUE(AUXCU_PRESS, 1u << 0);
CHECK_VALUE(AUXCU_CONFIRM, 1u << 1);
CHECK_VALUE(AUXCU_INCREMENT, 1u << 2);
CHECK_VALUE(AUXCU_DECREMENT, 1u << 3);
CHECK_VALUE(AUXCU_SHOW_MENU, 1u << 4);
CHECK_VALUE(AUXCU_PICK, 1u << 5);
CHECK_VALUE(AUXCU_CANCEL, 1u << 6);
CHECK_VALUE(AUXCU_OPEN, 1u << 7);
CHECK_VALUE(AUXCU_REPLACE_TEXT, 1u << 8);
CHECK_VALUE(AUXCU_FOCUS, 1u << 9);
CHECK_VALUE(AUXCU_SELECT, 1u << 10);
CHECK_VALUE(AUXCU_EXPAND, 1u << 11);
CHECK_VALUE(AUXCU_COLLAPSE, 1u << 12);
CHECK_VALUE(AUXCU_SCROLL_UP, 1u << 13);
CHECK_VALUE(AUXCU_SCROLL_DOWN, 1u << 14);
CHECK_VALUE(AUXCU_SCROLL_LEFT, 1u << 15);
CHECK_VALUE(AUXCU_SCROLL_RIGHT, 1u << 16);
CHECK_VALUE(AUXCU_SCROLL_TO_VISIBLE, 1u << 17);
CHECK_VALUE(AUXCU_PERMISSION_ACCESSIBILITY, 1u);
CHECK_VALUE(AUXCU_PERMISSION_SCREEN_RECORDING, 2u);
