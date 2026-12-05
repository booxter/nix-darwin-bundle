int *shared_value(void)
{
    static int value;
    return &value;
}
