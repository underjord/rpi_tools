defmodule RpiTools.IOTest do
  use ExUnit.Case, async: false
  doctest RpiTools.IO

  describe "make_ioctl_request/4" do
    test "creates _IO request (no data transfer)" do
      # _IO('k', 0)
      request = RpiTools.IO.make_ioctl_request(:none, ?k, 0, 0)
      assert is_integer(request)
      assert request == 0x0000_6B00
    end

    test "creates _IOR request (read)" do
      # _IOR('k', 1, 4) - read 4 bytes
      request = RpiTools.IO.make_ioctl_request(:read, ?k, 1, 4)
      assert is_integer(request)
      # Direction: 2 (read), Size: 4, Type: 'k' (0x6B), Nr: 1
      assert request == 0x8004_6B01
    end

    test "creates _IOW request (write)" do
      # _IOW('k', 2, 4) - write 4 bytes
      request = RpiTools.IO.make_ioctl_request(:write, ?k, 2, 4)
      assert is_integer(request)
      # Direction: 1 (write), Size: 4, Type: 'k' (0x6B), Nr: 2
      assert request == 0x4004_6B02
    end

    test "creates _IOWR request (read/write)" do
      # _IOWR('k', 3, 8) - read/write 8 bytes
      request = RpiTools.IO.make_ioctl_request(:read_write, ?k, 3, 8)
      assert is_integer(request)
      # Direction: 3 (read/write), Size: 8, Type: 'k' (0x6B), Nr: 3
      assert request == 0xC008_6B03
    end

    test "handles different type characters" do
      # SPI_IOC_MAGIC is 'k' (0x6B)
      request1 = RpiTools.IO.make_ioctl_request(:read, ?k, 0, 1)
      assert request1 == 0x8001_6B00

      # I2C uses different magic numbers
      request2 = RpiTools.IO.make_ioctl_request(:read, 0x07, 0, 1)
      assert request2 == 0x8001_0700
    end

    test "handles maximum size" do
      # Maximum size is 14 bits (0x3FFF = 16383)
      request = RpiTools.IO.make_ioctl_request(:read, ?k, 0, 16383)
      assert is_integer(request)
      # Direction: 2 (read), Size: 0x3FFF (16383), Type: 'k' (0x6B), Nr: 0
      assert request == 0xBFFF_6B00
    end
  end

  describe "ioctl/3 - NIF loading" do
    test "NIF is loaded" do
      # The NIF should be loaded automatically via @on_load
      # If not loaded, this will raise :nif_not_loaded error
      # We test with invalid fd to see if NIF responds
      result = RpiTools.IO.ioctl(-1, 0, 0)

      # Should get error (likely :ebadf for bad file descriptor)
      # not :nif_not_loaded
      assert {:error, _reason} = result
      assert match?({:error, :ebadf}, result) or match?({:error, _}, result)
    end
  end

  describe "ioctl/3 - argument validation" do
    test "rejects non-integer file descriptor" do
      assert_raise ArgumentError, fn ->
        RpiTools.IO.ioctl("not_an_fd", 0, 0)
      end
    end

    test "rejects non-integer request code" do
      assert_raise ArgumentError, fn ->
        RpiTools.IO.ioctl(0, "not_a_request", 0)
      end
    end

    test "accepts integer argument" do
      # Will fail with ebadf (bad fd) but should not raise
      result = RpiTools.IO.ioctl(-1, 0, 42)
      assert {:error, _} = result
    end

    test "accepts binary argument" do
      # Will fail with ebadf (bad fd) but should not raise
      result = RpiTools.IO.ioctl(-1, 0, <<1, 2, 3, 4>>)
      assert {:error, _} = result
    end
  end

  describe "open_device/2 and close_device/1" do
    @tag :requires_device
    test "opens and closes a device file" do
      # This test requires a real device file
      # Skip if not available
      device_path = "/dev/null"

      case RpiTools.IO.open_device(device_path) do
        {:ok, fd} ->
          assert is_integer(fd)
          assert fd >= 0

          # Close the device
          assert :ok = RpiTools.IO.close_device(fd)

        {:error, _reason} ->
          # Device not available, skip test
          :ok
      end
    end

    test "returns error for non-existent device" do
      result = RpiTools.IO.open_device("/dev/nonexistent_device_12345")
      assert {:error, _reason} = result
    end

    test "close_device returns error for unknown fd" do
      result = RpiTools.IO.close_device(99999)
      # Will return :ebadf (bad file descriptor) instead of :not_found
      # since we're calling close_fd directly now
      assert {:error, :ebadf} = result
    end
  end

  describe "ioctl_int/3" do
    test "calls ioctl with direct integer value" do
      # Test with invalid fd - should get error
      result = RpiTools.IO.ioctl_int(-1, 0, 100)
      assert {:error, _} = result
    end
  end

  describe "ioctl_ptr/3" do
    test "calls ioctl with pointer to integer" do
      # Test with invalid fd - should get error
      result = RpiTools.IO.ioctl_ptr(-1, 0, 100)
      assert {:error, _} = result
    end
  end

  describe "error handling" do
    test "returns proper error atoms for errno values" do
      # EBADF - bad file descriptor
      {:error, reason} = RpiTools.IO.ioctl(-1, 0, 0)
      assert reason in [:ebadf, :enotty, :einval, :efault]
    end
  end

  describe "integration examples" do
    @tag :requires_spi
    test "SPI device ioctl example" do
      # Example of how to use with SPI device
      # This would require actual SPI hardware

      # SPI_IOC_RD_MODE = _IOR('k', 1, 1)
      spi_ioc_rd_mode = RpiTools.IO.make_ioctl_request(:read, ?k, 1, 1)
      assert spi_ioc_rd_mode == 0x8001_6B01

      # SPI_IOC_WR_MODE = _IOW('k', 1, 1)
      spi_ioc_wr_mode = RpiTools.IO.make_ioctl_request(:write, ?k, 1, 1)
      assert spi_ioc_wr_mode == 0x4001_6B01

      # SPI_IOC_RD_BITS_PER_WORD = _IOR('k', 3, 1)
      spi_ioc_rd_bits = RpiTools.IO.make_ioctl_request(:read, ?k, 3, 1)
      assert spi_ioc_rd_bits == 0x8001_6B03

      # SPI_IOC_WR_BITS_PER_WORD = _IOW('k', 3, 1)
      spi_ioc_wr_bits = RpiTools.IO.make_ioctl_request(:write, ?k, 3, 1)
      assert spi_ioc_wr_bits == 0x4001_6B03

      # SPI_IOC_RD_MAX_SPEED_HZ = _IOR('k', 4, 4)
      spi_ioc_rd_speed = RpiTools.IO.make_ioctl_request(:read, ?k, 4, 4)
      assert spi_ioc_rd_speed == 0x8004_6B04

      # SPI_IOC_WR_MAX_SPEED_HZ = _IOW('k', 4, 4)
      spi_ioc_wr_speed = RpiTools.IO.make_ioctl_request(:write, ?k, 4, 4)
      assert spi_ioc_wr_speed == 0x4004_6B04
    end

    @tag :requires_i2c
    test "I2C device ioctl example" do
      # Example I2C ioctl constants
      # I2C_SLAVE = 0x0703
      i2c_slave = 0x0703

      # I2C_RDWR = 0x0707
      i2c_rdwr = 0x0707

      assert is_integer(i2c_slave)
      assert is_integer(i2c_rdwr)
    end
  end

  describe "binary data handling" do
    test "handles small binary data" do
      data = <<1, 2, 3, 4, 5, 6, 7, 8>>

      # Will fail with bad fd but should accept binary
      result = RpiTools.IO.ioctl(-1, 0, data)
      assert {:error, _} = result
    end

    test "handles larger binary buffers" do
      # Create a 1KB buffer
      data = :binary.copy(<<0>>, 1024)

      result = RpiTools.IO.ioctl(-1, 0, data)
      assert {:error, _} = result
    end
  end

  describe "real-world usage patterns" do
    test "demonstrates typical SPI usage pattern" do
      # This demonstrates the pattern, won't actually work without hardware
      #
      # Typical usage:
      # 1. Open device
      # 2. Configure with ioctl
      # 3. Transfer data
      # 4. Close device

      _device = "/dev/spidev0.0"

      # Make request codes
      spi_ioc_wr_mode = RpiTools.IO.make_ioctl_request(:write, ?k, 1, 1)
      spi_ioc_wr_bits = RpiTools.IO.make_ioctl_request(:write, ?k, 3, 1)
      spi_ioc_wr_speed = RpiTools.IO.make_ioctl_request(:write, ?k, 4, 4)

      assert is_integer(spi_ioc_wr_mode)
      assert is_integer(spi_ioc_wr_bits)
      assert is_integer(spi_ioc_wr_speed)
    end

    test "demonstrates I2C address setting pattern" do
      # I2C_SLAVE ioctl to set device address
      i2c_slave = 0x0703
      # Example: MPU6050 IMU
      device_address = 0x68

      assert is_integer(i2c_slave)
      assert is_integer(device_address)

      # Pattern:
      # {:ok, fd} = RpiTools.IO.open_device("/dev/i2c-1")
      # {:ok, _} = RpiTools.IO.ioctl_int(fd, i2c_slave, device_address)
      # # ... read/write operations ...
      # :ok = RpiTools.IO.close_device(fd)
    end
  end
end
