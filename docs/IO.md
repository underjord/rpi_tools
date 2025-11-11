# RpiTools.IO - ioctl System Call Interface

`RpiTools.IO` is a Native Implemented Function (NIF) module that provides Elixir bindings for the `ioctl` system call on Linux systems. This enables direct control of character devices like SPI, I2C, GPIO, and other hardware peripherals commonly used on Raspberry Pi and similar embedded Linux systems.

## Overview

The `ioctl` (input/output control) system call is used to manipulate device parameters of special files. It's essential for configuring and controlling hardware devices that expose a character device interface in `/dev/`.

## Installation

The module is part of the `rpi_tools` package. Ensure your `mix.exs` includes:

```elixir
def deps do
  [
    {:rpi_tools, "~> 0.1.0"}
  ]
end
```

The NIF will be compiled automatically when you run `mix deps.compile`.

## Requirements

- Linux operating system (tested on Raspberry Pi OS)
- Elixir 1.18 or later
- Erlang/OTP with NIF support
- GCC compiler (for building the NIF)
- Appropriate permissions to access device files (may require root or group membership)

## API Functions

### Core ioctl Functions

#### `ioctl/3`

The main ioctl function that handles both integer and binary arguments.

```elixir
@spec ioctl(non_neg_integer(), non_neg_integer(), non_neg_integer() | binary()) ::
        {:ok, non_neg_integer() | binary()} | {:error, atom()}
```

**Parameters:**
- `fd` - File descriptor (integer) of the opened device
- `request` - ioctl request code (integer)
- `arg` - Argument (integer or binary)

**Returns:**
- `{:ok, result}` - Success, where result is an integer or binary depending on the operation
- `{:error, reason}` - Failure, where reason is an errno atom (`:ebadf`, `:einval`, etc.)

**Examples:**

```elixir
# Integer argument (pointer semantics)
{:ok, value} = RpiTools.IO.ioctl(fd, 0x80047401, 0)

# Binary argument (for struct-based ioctls)
data = <<0, 0, 0, 0, 100, 0, 0, 0>>
{:ok, result_data} = RpiTools.IO.ioctl(fd, 0xC0087403, data)
```

#### `ioctl_int/3`

Direct integer value passing (by value, not pointer).

```elixir
@spec ioctl_int(non_neg_integer(), non_neg_integer(), non_neg_integer()) ::
        {:ok, integer()} | {:error, atom()}
```

Use this when the ioctl expects the integer argument passed directly rather than as a pointer.

**Example:**

```elixir
# Set I2C slave address
{:ok, _} = RpiTools.IO.ioctl_int(fd, 0x0703, 0x68)
```

#### `ioctl_ptr/3`

Integer argument passed by pointer (for read operations).

```elixir
@spec ioctl_ptr(non_neg_integer(), non_neg_integer(), integer()) ::
        {:ok, integer()} | {:error, atom()}
```

Use this when ioctl needs to modify an integer value (read operations).

**Example:**

```elixir
# Read a value from device
{:ok, read_value} = RpiTools.IO.ioctl_ptr(fd, 0x80047401, 0)
```

### Helper Functions

#### `make_ioctl_request/4`

Creates ioctl request codes from their components.

```elixir
@spec make_ioctl_request(
        :none | :read | :write | :read_write,
        non_neg_integer(),
        non_neg_integer(),
        non_neg_integer()
      ) :: non_neg_integer()
```

**Parameters:**
- `dir` - Direction: `:none`, `:read`, `:write`, or `:read_write`
- `type` - Type character (0-255), often called "magic number"
- `nr` - Command number (0-255)
- `size` - Size of argument in bytes (0-16383)

**Examples:**

```elixir
# _IO(type, nr) - no data transfer
request = RpiTools.IO.make_ioctl_request(:none, ?k, 0, 0)

# _IOR(type, nr, size) - read from driver
request = RpiTools.IO.make_ioctl_request(:read, ?k, 1, 4)

# _IOW(type, nr, size) - write to driver
request = RpiTools.IO.make_ioctl_request(:write, ?k, 2, 4)

# _IOWR(type, nr, size) - read and write
request = RpiTools.IO.make_ioctl_request(:read_write, ?k, 3, 8)
```

This function replicates the C macros `_IO()`, `_IOR()`, `_IOW()`, and `_IOWR()`.

#### `open_device/2`

Opens a device file and returns an integer file descriptor.

```elixir
@spec open_device(String.t(), [atom()]) :: {:ok, non_neg_integer()} | {:error, atom()}
```

**Parameters:**
- `path` - Path to device file (e.g., `"/dev/spidev0.0"`)
- `modes` - File open modes (default: `[:read, :write, :raw, :binary]`)

**Example:**

```elixir
{:ok, fd} = RpiTools.IO.open_device("/dev/i2c-1")
```

#### `close_device/1`

Closes a device file descriptor opened with `open_device/2`.

```elixir
@spec close_device(non_neg_integer()) :: :ok | {:error, atom()}
```

**Example:**

```elixir
:ok = RpiTools.IO.close_device(fd)
```

## Usage Examples

### SPI Device Communication

```elixir
defmodule MySPIDevice do
  alias RpiTools.IO

  def setup(device_path \\ "/dev/spidev0.0") do
    # Open device
    {:ok, fd} = IO.open_device(device_path)
    
    # Define SPI ioctl constants
    spi_ioc_wr_mode = IO.make_ioctl_request(:write, ?k, 1, 1)
    spi_ioc_wr_bits_per_word = IO.make_ioctl_request(:write, ?k, 3, 1)
    spi_ioc_wr_max_speed_hz = IO.make_ioctl_request(:write, ?k, 4, 4)
    
    # Configure SPI mode (mode 0)
    {:ok, _} = IO.ioctl_ptr(fd, spi_ioc_wr_mode, 0)
    
    # Set 8 bits per word
    {:ok, _} = IO.ioctl_ptr(fd, spi_ioc_wr_bits_per_word, 8)
    
    # Set speed to 1MHz (1000000 Hz)
    {:ok, _} = IO.ioctl_ptr(fd, spi_ioc_wr_max_speed_hz, 1_000_000)
    
    {:ok, fd}
  end
  
  def transfer(fd, data) when is_binary(data) do
    # SPI_IOC_MESSAGE(1) for a single transfer
    # This is a simplified example - real SPI_IOC_MESSAGE is more complex
    spi_ioc_transfer = IO.make_ioctl_request(:read_write, ?k, 0, byte_size(data))
    IO.ioctl(fd, spi_ioc_transfer, data)
  end
  
  def cleanup(fd) do
    IO.close_device(fd)
  end
end

# Usage
{:ok, fd} = MySPIDevice.setup()
{:ok, result} = MySPIDevice.transfer(fd, <<0x80, 0x00>>)
:ok = MySPIDevice.cleanup(fd)
```

### I2C Device Communication

```elixir
defmodule MyI2CDevice do
  alias RpiTools.IO
  
  @i2c_slave 0x0703  # I2C_SLAVE ioctl code
  
  def setup(device_path \\ "/dev/i2c-1", slave_address) do
    {:ok, fd} = IO.open_device(device_path)
    
    # Set the I2C slave address
    case IO.ioctl_int(fd, @i2c_slave, slave_address) do
      {:ok, _} -> {:ok, fd}
      {:error, reason} -> 
        IO.close_device(fd)
        {:error, reason}
    end
  end
  
  def read_register(fd, register, num_bytes) do
    # Write register address, then read data
    # This would need actual read/write file operations
    # combined with ioctl configuration
    :ok
  end
  
  def cleanup(fd) do
    IO.close_device(fd)
  end
end

# Usage with MPU6050 IMU
{:ok, fd} = MyI2CDevice.setup("/dev/i2c-1", 0x68)
# ... perform I2C operations ...
:ok = MyI2CDevice.cleanup(fd)
```

### GPIO Character Device

```elixir
defmodule MyGPIODevice do
  alias RpiTools.IO
  
  def setup(chip \\ "/dev/gpiochip0") do
    IO.open_device(chip)
  end
  
  def get_chip_info(fd) do
    # GPIO_GET_CHIPINFO_IOCTL = 0x8044B401
    gpio_get_chipinfo = IO.make_ioctl_request(:read, 0xB4, 0x01, 68)
    
    # Create a buffer for the chip info struct
    buffer = :binary.copy(<<0>>, 68)
    
    IO.ioctl(fd, gpio_get_chipinfo, buffer)
  end
  
  def cleanup(fd) do
    IO.close_device(fd)
  end
end
```

## Error Handling

The module returns standardized error atoms corresponding to errno values:

- `:eacces` - Permission denied
- `:ebadf` - Bad file descriptor
- `:efault` - Bad address
- `:einval` - Invalid argument
- `:enotty` - Not a typewriter (device doesn't support ioctl)
- `:enomem` - Out of memory
- `:eperm` - Operation not permitted
- `:eio` - I/O error
- `:ebusy` - Device or resource busy
- `:eagain` - Try again
- `:enodev` - No such device

Always pattern match on errors:

```elixir
case RpiTools.IO.ioctl(fd, request, arg) do
  {:ok, result} -> 
    # Handle success
    {:ok, result}
    
  {:error, :eacces} ->
    # Handle permission error
    {:error, "Permission denied - may need root"}
    
  {:error, :ebadf} ->
    # Handle bad file descriptor
    {:error, "Invalid file descriptor"}
    
  {:error, reason} ->
    # Handle other errors
    {:error, "ioctl failed: #{reason}"}
end
```

## Safety Considerations

### ⚠️ Important Warnings

1. **Direct Hardware Access**: This module provides direct access to hardware. Incorrect usage can:
   - Damage hardware components
   - Cause system instability
   - Lead to data corruption
   - Affect other processes using the same hardware

2. **Permissions**: Many device files require root privileges or membership in specific groups (like `gpio`, `spi`, `i2c`).

3. **Device Documentation**: Always consult the device driver documentation to understand:
   - Correct ioctl request codes
   - Expected argument formats
   - Proper initialization sequences
   - Device-specific constraints

4. **Binary Data**: When using binary arguments, ensure:
   - Correct byte ordering (endianness)
   - Proper struct padding and alignment
   - Buffer sizes match device expectations

### Best Practices

1. **Validate Input**: Always validate user input before passing to ioctl
2. **Error Handling**: Check and handle all error returns
3. **Resource Cleanup**: Always close devices when done
4. **Testing**: Test thoroughly in a safe environment
5. **Documentation**: Document the specific ioctl codes and their purposes in your code

## Common ioctl Request Codes

### SPI (`/dev/spidevX.Y`)

Magic number: `?k` (0x6B)

```elixir
# Mode
spi_ioc_rd_mode = make_ioctl_request(:read, ?k, 1, 1)
spi_ioc_wr_mode = make_ioctl_request(:write, ?k, 1, 1)

# Bits per word
spi_ioc_rd_bits_per_word = make_ioctl_request(:read, ?k, 3, 1)
spi_ioc_wr_bits_per_word = make_ioctl_request(:write, ?k, 3, 1)

# Max speed
spi_ioc_rd_max_speed_hz = make_ioctl_request(:read, ?k, 4, 4)
spi_ioc_wr_max_speed_hz = make_ioctl_request(:write, ?k, 4, 4)
```

### I2C (`/dev/i2c-X`)

```elixir
@i2c_retries 0x0701
@i2c_timeout 0x0702
@i2c_slave 0x0703
@i2c_slave_force 0x0706
@i2c_rdwr 0x0707
@i2c_pec 0x0708
@i2c_smbus 0x0720
```

### GPIO Character Device (`/dev/gpiochipX`)

Magic number: 0xB4

```elixir
gpio_get_chipinfo = make_ioctl_request(:read, 0xB4, 0x01, 68)
gpio_get_lineinfo = make_ioctl_request(:read_write, 0xB4, 0x02, 72)
gpio_get_linehandle = make_ioctl_request(:read_write, 0xB4, 0x03, 364)
```

## Troubleshooting

### NIF Not Loading

If you see `:nif_not_loaded` errors:

```bash
# Recompile the NIF
mix deps.clean rpi_tools --build
mix deps.compile rpi_tools

# Or if developing locally
mix clean
mix compile
```

### Permission Errors

```bash
# Add user to device groups
sudo usermod -a -G gpio,spi,i2c $USER

# Or run with sudo (not recommended for production)
sudo mix run
```

### Device Not Found

```bash
# Check if device exists
ls -l /dev/spidev* /dev/i2c* /dev/gpiochip*

# Enable interfaces on Raspberry Pi
sudo raspi-config
# Navigate to Interface Options -> Enable SPI/I2C
```

## Performance Notes

- The NIF provides near-native performance for ioctl calls
- No data copying overhead for binary arguments up to 8KB
- File descriptor management is lightweight
- Consider batching operations when possible to reduce syscall overhead

## Future Enhancements

Potential additions to this module:

- Helper functions for common device types (SPI, I2C, GPIO)
- Struct serialization/deserialization helpers
- Device discovery and enumeration
- Async ioctl operations for long-running commands
- Higher-level device abstractions

## Contributing

When contributing ioctl implementations for new devices:

1. Document the device and its ioctl interface
2. Include request code calculations
3. Provide working examples
4. Add tests (even if they require hardware)
5. Document hardware requirements

## References

- [Linux ioctl Documentation](https://man7.org/linux/man-pages/man2/ioctl.2.html)
- [SPI User Space API](https://www.kernel.org/doc/Documentation/spi/spidev)
- [I2C/SMBus Subsystem](https://www.kernel.org/doc/Documentation/i2c/dev-interface)
- [GPIO Character Device Userspace API](https://www.kernel.org/doc/html/latest/driver-api/gpio/chardev.html)

## License

This module is part of the `rpi_tools` package and is released under the Apache 2.0 License.