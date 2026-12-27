// SPDX-License-Identifier: BSD-2-Clause-Patent
#pragma once
#include <stdint.h>
namespace erhaiboard {
constexpr unsigned touchpad_x_max = 0xaccu;
constexpr unsigned touchpad_y_max = 0x65eu;
constexpr unsigned touchpad_counts_per_mm = 0x17u;
constexpr unsigned uart = 0x880000u;
constexpr unsigned wrapper = 0x8c0000u;
constexpr unsigned gcc = 0x100000u;
constexpr unsigned tlmm = 0xf100000u;
constexpr unsigned uart_spi = 0x175u;
constexpr unsigned tx_pin = 0x2u;
constexpr unsigned rx_pin = 0x3u;
constexpr unsigned direction_pin = 0x53u;
constexpr unsigned supply_pin = 0x55u;
constexpr unsigned detect_pin = 0x60u;
constexpr unsigned baud = 0xe1000u;
constexpr unsigned vote_register = 0x52010u;
constexpr unsigned engine_cbcr = 0x1e004u;
constexpr unsigned engine_vote_bit = 0x4u;
constexpr unsigned engine_rcg = 0x1e014u;
constexpr unsigned smmu = 0x15000000u;
constexpr unsigned smmu_size = 0x100000u;
constexpr unsigned wrapper_sid = 0x423u;
constexpr unsigned hall_gpio = 0x61u;
constexpr unsigned hall_active_low = 0x1u;
constexpr uint8_t modifier_map[8] = {0, 1, 3, 2, 6, 5, 7, 6};
constexpr uint8_t fn_key = 0x72u;
constexpr uint8_t fn_keys[][2] = {{0x2a, 0x4c}, {0x46, 0x3e}, {0x4f, 0x4d}, {0x50, 0x4a}, {0x51, 0x4e}, {0x52, 0x4b}, {0x68, 0x3c}, {0x6b, 0x3d}, {0x6c, 0x3d}, {0x73, 0x3f}};
constexpr uint16_t fn_consumer[][2] = {{0x6f, 0x3b}, {0x70, 0x3a}, {0xb5, 0x42}, {0xb6, 0x40}, {0xcd, 0x41}, {0xe2, 0x43}, {0xe9, 0x45}, {0xea, 0x44}, {0x38e, 0x3f}, {0x391, 0x3c}, {0x392, 0x3d}};
constexpr uint16_t consumer_keys[][2] = {{0x224, 0x29}};
constexpr uint16_t consumer_map[][2] = {{0x38e, 0x19e}, {0x390, 0x29d}, {0x393, 0x221}, {0x394, 0x29f}};
}
