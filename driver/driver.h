#pragma once

#include "rawaccel.hpp"
#include "rawaccel-io-def.h"

#include <kbdmou.h>
#include <wdf.h>

#if DBG
#define DebugPrint(_x_) DbgPrint _x_
#else
#define DebugPrint(_x_)
#endif

#define NTDEVICE_NAME         L"\\Device\\rawaccel"
#define SYMBOLIC_NAME_STRING  L"\\DosDevices\\rawaccel"

using counter_t = long long;
namespace ra = rawaccel;

// Everything the input callback reads that DeviceSetup can change.
// Two copies are kept per device (double buffering): DeviceSetup fills the
// inactive copy at PASSIVE_LEVEL, then flips the active index while holding
// the device spin lock. The callback holds the same lock while it processes
// packets, so it never sees a half-written configuration.
struct device_state {
    bool enable;
    bool keep_time;
    bool set_extra_info;
    bool passthrough;   // settings are an exact identity -> skip the math
    double input_dpi_normalization_factor;
    ra::time_clamp clamp;
    ra::modifier mod;
    ra::modifier_settings mod_settings;
    ra::speed_processor speed_processor;
};

typedef struct _DEVICE_EXTENSION {
    KSPIN_LOCK state_lock;
    LONG active_state;
    device_state state[2];
    counter_t counter;
    vec2d carry;
    CONNECT_DATA UpperConnectData;
    WCHAR dev_id[ra::MAX_DEV_ID_LEN];
} DEVICE_EXTENSION, *PDEVICE_EXTENSION;

WDF_DECLARE_CONTEXT_TYPE_WITH_NAME(DEVICE_EXTENSION, FilterGetData)

EXTERN_C_START

DRIVER_INITIALIZE DriverEntry;

EVT_WDF_DRIVER_DEVICE_ADD EvtDeviceAdd;
EVT_WDF_IO_QUEUE_IO_INTERNAL_DEVICE_CONTROL EvtIoInternalDeviceControl;
EVT_WDF_IO_QUEUE_IO_DEVICE_CONTROL RawaccelControl;
EVT_WDF_OBJECT_CONTEXT_CLEANUP DeviceCleanup;

VOID DeviceSetup(WDFOBJECT);
VOID PublishDeviceState(PDEVICE_EXTENSION, LONG);
VOID WriteDelay(VOID);
NTSTATUS ApplySettings(const void*, size_t, bool);
VOID LoadPersistedSettings(VOID);
VOID RawaccelInit(WDFDRIVER);
NTSTATUS CreateControlDevice(WDFDRIVER);

EXTERN_C_END

VOID RawaccelCallback(
    IN PDEVICE_OBJECT DeviceObject,
    IN PMOUSE_INPUT_DATA InputDataStart,
    IN PMOUSE_INPUT_DATA InputDataEnd,
    IN OUT PULONG InputDataConsumed
);

VOID DispatchPassThrough(
    _In_ WDFREQUEST Request,
    _In_ WDFIOTARGET Target
);
