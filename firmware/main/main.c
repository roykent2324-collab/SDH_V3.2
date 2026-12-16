#include <inttypes.h>
#include <stdbool.h>
#include <stdio.h>
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "esp_err.h"
#include "esp_timer.h"
#include "driver/i2c_master.h"
#include "qmi8658.h"

// 旧 v3 接线表的 I²C 脚（沿用，待现场核对；见 docs/week01/wiring.md）
#define PIN_I2C_SDA 8
#define PIN_I2C_SCL 9

#define SAMPLE_PERIOD_MS 10  // 100 Hz 采样
#define RETRY_DELAY_MS 2000

static i2c_master_bus_handle_t s_bus;
static qmi8658_t s_imu;

static esp_err_t imu_setup(void)
{
    i2c_master_bus_config_t bus_cfg = {
        .i2c_port = I2C_NUM_0,
        .sda_io_num = PIN_I2C_SDA,
        .scl_io_num = PIN_I2C_SCL,
        .clk_source = I2C_CLK_SRC_DEFAULT,
        .glitch_ignore_cnt = 7,
        .flags.enable_internal_pullup = true,
    };
    esp_err_t err = i2c_new_master_bus(&bus_cfg, &s_bus);
    if (err != ESP_OK) {
        return err;
    }
    return qmi8658_init(s_bus, &s_imu);
}

// 台架诊断：IMU 找不到时扫一遍总线（0x08..0x77），打印所有应答地址
static int i2c_scan(i2c_master_bus_handle_t bus)
{
    int found = 0;
    for (uint16_t a = 0x08; a <= 0x77; a++) {
        if (i2c_master_probe(bus, a, 20) == ESP_OK) {
            printf("# i2c ack 0x%02X\n", (unsigned)a);
            found++;
        }
    }
    return found;
}

void app_main(void)
{
    printf("\n# sdh_imu_test v0.1 (" __DATE__ " " __TIME__ ") i2c sda=%d scl=%d 100Hz\n",
           PIN_I2C_SDA, PIN_I2C_SCL);

    bool scanned = false;
    while (1) {
        esp_err_t err = imu_setup();
        if (err == ESP_OK) {
            break;
        }
        if (!scanned) {
            int acks = i2c_scan(s_bus);
            printf("# i2c scan sda=%d scl=%d 0x08..0x77: %d device(s) acked\n",
                   PIN_I2C_SDA, PIN_I2C_SCL, acks);
            scanned = true;
        }
        printf("E imu_init err=%s (retry %d ms)\n", esp_err_to_name(err), RETRY_DELAY_MS);
        if (s_bus) {
            i2c_del_master_bus(s_bus);
            s_bus = NULL;
        }
        vTaskDelay(pdMS_TO_TICKS(RETRY_DELAY_MS));
    }

    printf("# qmi8658 addr=0x%02X whoami=0x%02X rev=0x%02X (expect whoami=0x%02X)\n",
           s_imu.addr, s_imu.whoami, s_imu.rev, QMI8658_WHOAMI_VAL);
    printf("# fields: I seq t_ms ax ay az gx gy gz | g=raw*8/32768 dps=raw*1024/32768\n");

    uint32_t seq = 0;
    TickType_t last = xTaskGetTickCount();
    const TickType_t period = pdMS_TO_TICKS(SAMPLE_PERIOD_MS);
    while (1) {
        qmi8658_sample_t s;
        esp_err_t err = qmi8658_read(&s_imu, &s);
        uint32_t t_ms = (uint32_t)(esp_timer_get_time() / 1000);
        if (err == ESP_OK) {
            printf("I %" PRIu32 " %" PRIu32 " %d %d %d %d %d %d\n",
                   seq, t_ms, s.ax, s.ay, s.az, s.gx, s.gy, s.gz);
        } else {
            printf("E %" PRIu32 " %" PRIu32 " %s\n", seq, t_ms, esp_err_to_name(err));
        }
        seq++;
        vTaskDelayUntil(&last, period);
    }
}
