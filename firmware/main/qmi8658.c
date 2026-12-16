#include "qmi8658.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"

#define REG_WHOAMI 0x00
#define REG_REVISION 0x01
#define REG_CTRL1 0x02
#define REG_CTRL2 0x03
#define REG_CTRL3 0x04
#define REG_CTRL7 0x08
#define REG_RST_RESULT 0x4D
#define REG_RESET 0x60
#define REG_AX_L 0x35

#define RESET_CMD 0xB0
#define RST_RESULT_OK 0x80
#define CTRL1_ADDR_AI 0x40  // 地址自增 + 小端

#define I2C_TIMEOUT_MS 50

static esp_err_t reg_read(i2c_master_dev_handle_t dev, uint8_t reg, uint8_t *buf, size_t len)
{
    return i2c_master_transmit_receive(dev, &reg, 1, buf, len, I2C_TIMEOUT_MS);
}

static esp_err_t reg_write(i2c_master_dev_handle_t dev, uint8_t reg, uint8_t val)
{
    uint8_t b[2] = {reg, val};
    return i2c_master_transmit(dev, b, sizeof(b), I2C_TIMEOUT_MS);
}

esp_err_t qmi8658_init(i2c_master_bus_handle_t bus, qmi8658_t *imu)
{
    const uint8_t addrs[2] = {QMI8658_ADDR_PRIMARY, QMI8658_ADDR_ALT};
    bool found = false;
    for (int i = 0; i < 2; i++) {
        if (i2c_master_probe(bus, addrs[i], I2C_TIMEOUT_MS) == ESP_OK) {
            imu->addr = addrs[i];
            found = true;
            break;
        }
    }
    if (!found) {
        return ESP_ERR_NOT_FOUND;
    }

    i2c_device_config_t dev_cfg = {
        .dev_addr_length = I2C_ADDR_BIT_LEN_7,
        .device_address = imu->addr,
        .scl_speed_hz = 100000,  // 100 kHz：旧 v3 实机同频，排线/上拉不讲究时更稳；读 12 字节约 1.3 ms << 10 ms 周期
    };
    esp_err_t err = i2c_master_bus_add_device(bus, &dev_cfg, &imu->dev);
    if (err != ESP_OK) {
        return err;
    }

    // 复位：写入后芯片会 NACK 约 2 ms，轮询 RST_RESULT==0x80 表示完成（最长约 500 ms）
    err = reg_write(imu->dev, REG_RESET, RESET_CMD);
    if (err != ESP_OK) {
        return err;
    }
    vTaskDelay(pdMS_TO_TICKS(2));
    bool reset_ok = false;
    for (int i = 0; i < 50; i++) {
        uint8_t r = 0;
        if (reg_read(imu->dev, REG_RST_RESULT, &r, 1) == ESP_OK && r == RST_RESULT_OK) {
            reset_ok = true;
            break;
        }
        vTaskDelay(pdMS_TO_TICKS(10));
    }
    if (!reset_ok) {
        return ESP_ERR_TIMEOUT;
    }

    err = reg_write(imu->dev, REG_CTRL1, CTRL1_ADDR_AI);
    if (err == ESP_OK) err = reg_write(imu->dev, REG_CTRL2, QMI8658_CTRL2_VAL);
    if (err == ESP_OK) err = reg_write(imu->dev, REG_CTRL3, QMI8658_CTRL3_VAL);
    if (err == ESP_OK) err = reg_write(imu->dev, REG_CTRL7, QMI8658_CTRL7_VAL);
    if (err != ESP_OK) {
        return err;
    }
    vTaskDelay(pdMS_TO_TICKS(20));

    reg_read(imu->dev, REG_WHOAMI, &imu->whoami, 1);
    reg_read(imu->dev, REG_REVISION, &imu->rev, 1);
    return ESP_OK;
}

esp_err_t qmi8658_read(qmi8658_t *imu, qmi8658_sample_t *out)
{
    uint8_t b[12];
    esp_err_t err = reg_read(imu->dev, REG_AX_L, b, sizeof(b));
    if (err != ESP_OK) {
        return err;
    }
    out->ax = (int16_t)((b[1] << 8) | b[0]);
    out->ay = (int16_t)((b[3] << 8) | b[2]);
    out->az = (int16_t)((b[5] << 8) | b[4]);
    out->gx = (int16_t)((b[7] << 8) | b[6]);
    out->gy = (int16_t)((b[9] << 8) | b[8]);
    out->gz = (int16_t)((b[11] << 8) | b[10]);
    return ESP_OK;
}
