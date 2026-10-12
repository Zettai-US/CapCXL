typedef unsigned int svBitVecVal;

void svt_pcie_sled_dpi_createsource(const char *source_name)
{
    (void)source_name;
}

void svt_pcie_sled_dpi_DataStream_append(
    const char *scope_name,
    long long timestamp,
    int direction,
    const svBitVecVal *length,
    const svBitVecVal *header)
{
    (void)scope_name;
    (void)timestamp;
    (void)direction;
    (void)length;
    (void)header;
}

void svt_sled_dpi_MetaData(
    const char *scope_name,
    const char *var_name,
    const svBitVecVal *var_val)
{
    (void)scope_name;
    (void)var_name;
    (void)var_val;
}
