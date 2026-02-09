[Back](index.md)

# FSS Test suite results

------------------------------------------------------------------------

Traceability

<div class="content">

| Test Name                    | Verification item     |
|------------------------------|-----------------------|
| address_scrambling_test      | VIT_FLASH_CTRL_FNC_6  |
| ahb_cmd_program_word_test    | VIT_FLASH_CTRL_FNC_12 |
|                              | VIT_FLASH_CTRL_FNC_17 |
| isap_test                    | VIT_FLASH_CTRL_FNC_10 |
| dmi_opcode_program_test      | VIT_FLASH_CTRL_FNC_10 |
|                              | VIT_FLASH_CTRL_FNC_11 |
|                              | VIT_FLASH_CTRL_FNC_56 |
|                              | VIT_FLASH_CTRL_FNC_59 |
| register_reset_test          | VIT_FLASH_CTRL_FNC_2  |
| ecc_test                     | VIT_FLASH_CTRL_FNC_7  |
|                              | VIT_FLASH_CTRL_FNC_8  |
|                              | VIT_FLASH_CTRL_FNC_20 |
|                              | VIT_FLASH_CTRL_FNC_21 |
|                              | VIT_FLASH_CTRL_FNC_38 |
|                              | VIT_FLASH_CTRL_FNC_39 |
|                              | VIT_FLASH_CTRL_FNC_49 |
|                              | VIT_FLASH_CTRL_FNC_50 |
|                              | VIT_FLASH_CTRL_FNC_52 |
|                              | VIT_FLASH_CTRL_FNC_53 |
|                              | VIT_FLASH_CTRL_FNC_54 |
| dmi_rw_access_test           | VIT_FLASH_CTRL_FNC_11 |
|                              | VIT_FLASH_CTRL_FNC_55 |
|                              | VIT_FLASH_CTRL_FNC_58 |
| interrupts_test              | VIT_FLASH_CTRL_FNC_13 |
|                              | VIT_FLASH_CTRL_FNC_14 |
|                              | VIT_FLASH_CTRL_FNC_44 |
|                              | VIT_FLASH_CTRL_FNC_45 |
|                              | VIT_FLASH_CTRL_FNC_46 |
|                              | VIT_FLASH_CTRL_FNC_47 |
|                              | VIT_FLASH_CTRL_FNC_48 |
|                              | VIT_FLASH_CTRL_FNC_54 |
|                              | VIT_FLASH_CTRL_FNC_65 |
|                              | VIT_FLASH_CTRL_FNC_66 |
|                              | VIT_FLASH_CTRL_FNC_67 |
|                              | VIT_FLASH_CTRL_FNC_68 |
|                              | VIT_FLASH_CTRL_FNC_69 |
|                              | VIT_FLASH_CTRL_FNC_70 |
|                              | VIT_FLASH_CTRL_FNC_71 |
|                              | VIT_FLASH_CTRL_FNC_72 |
| cmd_bit_flip_test            | VIT_FLASH_CTRL_FNC_42 |
|                              | VIT_FLASH_CTRL_FNC_43 |
| ahb_cmd_encrypt_decrypt_test | VIT_FLASH_CTRL_FNC_10 |
|                              | VIT_FLASH_CTRL_FNC_12 |
|                              | VIT_FLASH_CTRL_FNC_16 |
|                              | VIT_FLASH_CTRL_FNC_29 |
|                              | VIT_FLASH_CTRL_FNC_59 |
|                              | VIT_FLASH_CTRL_FNC_64 |
| ahb_cmd_flash_erase_test     | VIT_FLASH_CTRL_FNC_23 |
|                              | VIT_FLASH_CTRL_FNC_24 |
|                              | VIT_FLASH_CTRL_FNC_25 |
|                              | VIT_FLASH_CTRL_FNC_26 |
|                              | VIT_FLASH_CTRL_FNC_27 |
| ahb_rw_access_test           | VIT_FLASH_CTRL_FNC_4  |
|                              | VIT_FLASH_CTRL_FNC_5  |
| debug_mode_test              | VIT_FLASH_CTRL_FNC_63 |
| kbus_ktype_test              | VIT_FLASH_CTRL_FNC_60 |
|                              | VIT_FLASH_CTRL_FNC_61 |
| sector_refresh_test          | VIT_FLASH_CTRL_FNC_32 |
| ahb_cmd_flush_ram_test       | VIT_FLASH_CTRL_FNC_30 |
| nvr_and_rdn_pages_test       | VIT_FLASH_CTRL_FNC_19 |
|                              | VIT_FLASH_CTRL_FNC_62 |
| vt_analysis_test             | VIT_FLASH_CTRL_FNC_9  |
|                              | VIT_FLASH_CTRL_FNC_22 |
|                              | VIT_FLASH_CTRL_FNC_31 |
|                              | VIT_FLASH_CTRL_FNC_51 |
|                              | VIT_FLASH_CTRL_FNC_54 |
| dmi_opcode_erase_test        | VIT_FLASH_CTRL_FNC_11 |
| register_access_test         | VIT_FLASH_CTRL_FNC_1  |
|                              | VIT_FLASH_CTRL_FNC_41 |
| dmi_opcode_flush_test        | VIT_FLASH_CTRL_FNC_11 |
|                              | VIT_FLASH_CTRL_FNC_57 |
| ahb_cmd_read_to_ram_test     | VIT_FLASH_CTRL_FNC_12 |
|                              | VIT_FLASH_CTRL_FNC_28 |
| isap_errors_test             | VIT_FLASH_CTRL_FNC_35 |
|                              | VIT_FLASH_CTRL_FNC_36 |
|                              | VIT_FLASH_CTRL_FNC_37 |
| power_state_test             | VIT_FLASH_CTRL_FNC_33 |
|                              | VIT_FLASH_CTRL_FNC_34 |
| ahb_cmd_program_raw_test     | VIT_FLASH_CTRL_FNC_12 |
|                              | VIT_FLASH_CTRL_FNC_15 |

</div>

Test results

<div class="content">

| Test Name                    | Passing | Total | Pass Rate |
|------------------------------|---------|-------|-----------|
| dummy_test                   | 10      | 10    | 100.00    |
| dummy_test_dmi               | 10      | 10    | 100.00    |
| dummy_test_dmi_isap          | 10      | 10    | 100.00    |
| dummy_test_isap              | 10      | 10    | 100.00    |
| register_reset_test          | 10      | 10    | 100.00    |
| register_access_test         | 10      | 10    | 100.00    |
| ahb_rw_access_test           | 10      | 10    | 100.00    |
| ahb_cmd_program_word_test    | 10      | 10    | 100.00    |
| ahb_cmd_program_raw_test     | 10      | 10    | 100.00    |
| ahb_cmd_flush_ram_test       | 10      | 10    | 100.00    |
| ahb_cmd_read_to_ram_test     | 10      | 10    | 100.00    |
| ahb_cmd_flash_erase_test     | 10      | 10    | 100.00    |
| ahb_cmd_encrypt_decrypt_test | 10      | 10    | 100.00    |
| kbus_error_test              | 10      | 10    | 100.00    |
| isap_errors_test             | 10      | 10    | 100.00    |
| dmi_rw_access_test           | 10      | 10    | 100.00    |
| dmi_opcode_program_test      | 10      | 10    | 100.00    |
| dmi_opcode_flush_test        | 10      | 10    | 100.00    |
| dmi_opcode_erase_test        | 10      | 10    | 100.00    |
| address_scrambling_test      | 10      | 10    | 100.00    |
| nvr_and_rdn_pages_test       | 10      | 10    | 100.00    |
| ecc_test                     | 10      | 10    | 100.00    |
| interrupts_test              | 10      | 10    | 100.00    |
| debug_mode_test              | 10      | 10    | 100.00    |
| vt_analysis_test             | 10      | 10    | 100.00    |
| read_modes_test              | 10      | 10    | 100.00    |
| power_state_test             | 10      | 10    | 100.00    |
| kbus_ktype_test              | 10      | 10    | 100.00    |
| cmd_bit_flip_test            | 10      | 10    | 100.00    |
| isap_test                    | 10      | 10    | 100.00    |
| sector_refresh_test          | 0       | 10    | 0.00      |
| Total                        | 300     | 310   | 96.77     |

</div>
