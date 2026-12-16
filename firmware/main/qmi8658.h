#pragma once

#include <stdint.h>
#include "esp_err.h"
#include "driver/i2c_master.h"

// QMI8658C 六轴 IMU 最小驱动：I²C 探测（0x6B / 0x6A）、复位、配置、读六轴。

#define QMI8658_ADDR_PRIMARY 0x6B
#define QMI8658_ADDR_ALT     0x6A
#define QMI8658_WHOAMI_VAL   0x05

// 配置：加速度 ±8g / 125 Hz ODR；陀螺 ±1024 dps / 112.1 Hz（6DOF 下实际 ODR 由陀螺决定）
#define QMI8658_CTRL2_VAL 0x26  // aFS=010(±8g), aODR=0110(125 Hz)
#define QMI8658_CTRL3_VAL 0x66  // gFS=110(±1024 dps), gODR=0110(112.1 Hz)
#define QMI8658_CTRL7_VAL 0x03  // bit0 加速度使能 + bit1 陀螺使能

typedef struct {
    int16_t ax, ay, az;  // 原始计数：g = raw * 8 / 32768
    int16_t gx, gy, gz;  // 原始计数：dps = raw * 1024 / 32768
} qmi8658_sample_t;

typedef struct {
    i2c_master_dev_handle_t dev;
    uint8_t addr;
    uint8_t whoami;
    uint8_t rev;
} qmi8658_t;

// 探测设备（先 0x6B 后 0x6A）→ 复位 → 配置量程/ODR → 使能加速度与陀螺。
esp_err_t qmi8658_init(i2c_master_bus_handle_t bus, qmi8658_t *imu);

// 从 0x35（AX_L）连续读 12 字节（加速度 + 陀螺，小端）。
esp_err_t qmi8658_read(qmi8658_t *imu, qmi8658_sample_t *out);
