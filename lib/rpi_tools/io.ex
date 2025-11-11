defmodule RpiTools.IO do
  @moduledoc """
  Native Implemented Functions for performing ioctl operations on character devices.

  This module provides a low-level interface to the ioctl system call, which is used
  to control device-specific operations on character devices (like SPI, I2C, GPIO, etc.)
  on Raspberry Pi and other Linux systems.

  ## Usage

      # Open a device file descriptor (using standard File.open! or :file.open)
      {:ok, fd} = :file.open("/dev/spidev0.0", [:read, :write, :raw, :binary])
      fd_int = :erlang:port_info(fd, :id) |> elem(1)

      # Perform an ioctl operation
      case RpiTools.IO.ioctl(fd_int, request_code, arg) do
        {:ok, result} -> IO.puts("ioctl succeeded: \#{result}")
        {:error, reason} -> IO.puts("ioctl failed: \#{reason}")
      end

  ## Safety

  This module provides direct access to system ioctl calls. Incorrect usage can:
  - Cause system instability
  - Damage hardware
  - Cause data corruption

  Always ensure you understand the device's ioctl interface before using it.
  """

  @on_load :load_nifs

  @doc false
  def load_nifs do
    nif_file = ~c"#{:code.priv_dir(:rpi_tools)}/rpi_tools_io"

    case :erlang.load_nif(nif_file, 0) do
      :ok -> :ok
      {:error, {:reload, _}} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Performs an ioctl system call on a file descriptor.

  ## Parameters

    * `fd` - The file descriptor (integer) of the opened device
    * `request` - The ioctl request code (integer)
    * `arg` - The argument to pass to ioctl (integer or binary)

  ## Returns

    * `{:ok, result}` - On success, where result is an integer or binary depending on the operation
    * `{:error, reason}` - On failure, where reason is an atom describing the error

  ## Examples

      # Read operation with integer argument
      {:ok, value} = RpiTools.IO.ioctl(fd, 0x80047401, 0)

      # Write operation with integer argument
      {:ok, _} = RpiTools.IO.ioctl(fd, 0x40047402, 8)

      # Operation with binary data (for struct-based ioctls)
      data = <<0, 0, 0, 0, 100, 0, 0, 0>>
      {:ok, result} = RpiTools.IO.ioctl(fd, 0xC0087403, data)

  """
  @spec ioctl(non_neg_integer(), non_neg_integer(), non_neg_integer() | binary()) ::
          {:ok, non_neg_integer() | binary()} | {:error, atom()}
  def ioctl(_fd, _request, _arg) do
    :erlang.nif_error(:nif_not_loaded)
  end

  @doc """
  Performs an ioctl system call with direct integer argument passing.

  This variant passes the integer argument directly (by value) rather than by pointer.
  Use this for ioctl operations that don't modify the argument value.

  ## Parameters

    * `fd` - The file descriptor (integer) of the opened device
    * `request` - The ioctl request code (integer)
    * `arg` - The argument to pass directly to ioctl (integer)

  ## Returns

    * `{:ok, result}` - On success, where result is the return code from ioctl
    * `{:error, reason}` - On failure, where reason is an atom describing the error

  ## Examples

      {:ok, result} = RpiTools.IO.ioctl_int(fd, 0x40047402, 8)

  """
  @spec ioctl_int(non_neg_integer(), non_neg_integer(), non_neg_integer()) ::
          {:ok, integer()} | {:error, atom()}
  def ioctl_int(_fd, _request, _arg) do
    :erlang.nif_error(:nif_not_loaded)
  end

  @doc """
  Performs an ioctl system call with a pointer to an integer argument.

  This variant passes the integer argument by pointer, allowing ioctl to modify it.
  Use this for ioctl operations that read values into an integer variable.

  ## Parameters

    * `fd` - The file descriptor (integer) of the opened device
    * `request` - The ioctl request code (integer)
    * `arg` - The initial argument value (integer)

  ## Returns

    * `{:ok, modified_value}` - On success, where modified_value is the value after ioctl
    * `{:error, reason}` - On failure, where reason is an atom describing the error

  ## Examples

      {:ok, value} = RpiTools.IO.ioctl_ptr(fd, 0x80047401, 0)

  """
  @spec ioctl_ptr(non_neg_integer(), non_neg_integer(), integer()) ::
          {:ok, integer()} | {:error, atom()}
  def ioctl_ptr(_fd, _request, _arg) do
    :erlang.nif_error(:nif_not_loaded)
  end

  @doc """
  Opens a file and returns its file descriptor (NIF implementation).

  This is a low-level NIF function that directly calls the C `open()` system call.

  ## Parameters

    * `path` - Path to the file as a binary/string
    * `flags` - Open flags as an integer (see `open_device/2` for higher-level API)

  ## Returns

    * `{:ok, fd}` - On success, where fd is the file descriptor integer
    * `{:error, reason}` - On failure

  """
  @spec open_fd(binary(), integer()) :: {:ok, non_neg_integer()} | {:error, atom()}
  def open_fd(_path, _flags) do
    :erlang.nif_error(:nif_not_loaded)
  end

  @doc """
  Closes a file descriptor (NIF implementation).

  This is a low-level NIF function that directly calls the C `close()` system call.

  ## Parameters

    * `fd` - File descriptor to close

  ## Returns

    * `:ok` - On success
    * `{:error, reason}` - On failure

  """
  @spec close_fd(non_neg_integer()) :: :ok | {:error, atom()}
  def close_fd(_fd) do
    :erlang.nif_error(:nif_not_loaded)
  end

  @doc """
  Helper function to create an ioctl request code.

  Many ioctl request codes are created using macros like _IO, _IOR, _IOW, _IOWR.
  This function helps create these codes in Elixir.

  ## Parameters

    * `dir` - Direction: `:none`, `:read`, `:write`, or `:read_write`
    * `type` - The type character (0-255)
    * `nr` - The number (0-255)
    * `size` - The size of the argument in bytes (0-16383)

  ## Returns

    * The ioctl request code as an integer

  ## Examples

      # _IO(type, nr) - no data transfer
      request = RpiTools.IO.make_ioctl_request(:none, ?k, 0, 0)

      # _IOR(type, nr, size) - read from driver
      request = RpiTools.IO.make_ioctl_request(:read, ?k, 1, 4)

      # _IOW(type, nr, size) - write to driver
      request = RpiTools.IO.make_ioctl_request(:write, ?k, 2, 4)

      # _IOWR(type, nr, size) - read and write
      request = RpiTools.IO.make_ioctl_request(:read_write, ?k, 3, 8)

  """
  @spec make_ioctl_request(
          :none | :read | :write | :read_write,
          non_neg_integer(),
          non_neg_integer(),
          non_neg_integer()
        ) :: non_neg_integer()
  def make_ioctl_request(dir, type, nr, size) do
    dir_bits =
      case dir do
        :none -> 0
        :write -> 1
        :read -> 2
        :read_write -> 3
      end

    # Standard Linux ioctl encoding: dir(2) | size(14) | type(8) | nr(8)
    Bitwise.bor(
      Bitwise.bor(
        Bitwise.bsl(dir_bits, 30),
        Bitwise.bsl(Bitwise.band(size, 0x3FFF), 16)
      ),
      Bitwise.bor(
        Bitwise.bsl(Bitwise.band(type, 0xFF), 8),
        Bitwise.band(nr, 0xFF)
      )
    )
  end

  @doc """
  Opens a device file and returns its file descriptor as an integer.

  This is a convenience function that wraps the `open_fd/2` NIF to open device files
  with common default flags for device access.

  ## Parameters

    * `path` - Path to the device file (e.g., "/dev/spidev0.0")
    * `flags` - Open flags as a list of atoms (default: `[:read, :write]`)

  Valid flags:
    * `:read` - Open for reading (O_RDONLY when used alone)
    * `:write` - Open for writing (O_WRONLY when used alone)
    * `:read_write` - Open for reading and writing (O_RDWR)
    * `:nonblock` - Non-blocking mode (O_NONBLOCK)
    * `:append` - Append mode (O_APPEND)
    * `:sync` - Synchronous I/O (O_SYNC)
    * `:create` - Create if doesn't exist (O_CREAT)
    * `:truncate` - Truncate to zero length (O_TRUNC)
    * `:exclusive` - Fail if file exists with :create (O_EXCL)

  ## Returns

    * `{:ok, fd}` - On success, where fd is the integer file descriptor
    * `{:error, reason}` - On failure

  ## Examples

      {:ok, fd} = RpiTools.IO.open_device("/dev/i2c-1")
      {:ok, _} = RpiTools.IO.ioctl(fd, request, arg)
      :ok = RpiTools.IO.close_device(fd)

  """
  @spec open_device(String.t(), [atom()]) :: {:ok, non_neg_integer()} | {:error, atom()}
  def open_device(path, flags \\ [:read, :write]) do
    # Convert flag atoms to integer flags (O_* constants)
    flags_int = flags_to_int(flags)
    open_fd(path, flags_int)
  end

  @doc """
  Closes a device file descriptor opened with `open_device/2`.

  ## Parameters

    * `fd` - The file descriptor returned by `open_device/2`

  ## Returns

    * `:ok` - On success
    * `{:error, reason}` - On failure

  ## Examples

      {:ok, fd} = RpiTools.IO.open_device("/dev/spidev0.0")
      # ... perform operations ...
      :ok = RpiTools.IO.close_device(fd)

  """
  @spec close_device(non_neg_integer()) :: :ok | {:error, atom()}
  def close_device(fd) when is_integer(fd) do
    close_fd(fd)
  end

  # Private helper to convert flag atoms to integer flags
  # Based on common Linux O_* constants
  defp flags_to_int(flags) do
    # O_RDONLY = 0x0000
    # O_WRONLY = 0x0001
    # O_RDWR = 0x0002
    # O_NONBLOCK = 0x0800
    # O_APPEND = 0x0400
    # O_SYNC = 0x1000
    # O_CREAT = 0x0040
    # O_TRUNC = 0x0200
    # O_EXCL = 0x0080

    base_flags =
      cond do
        :read_write in flags -> 0x0002
        :write in flags -> 0x0001
        :read in flags -> 0x0000
        # Default to read-write
        true -> 0x0002
      end

    extra_flags =
      Enum.reduce(flags, 0, fn flag, acc ->
        case flag do
          :nonblock -> Bitwise.bor(acc, 0x0800)
          :append -> Bitwise.bor(acc, 0x0400)
          :sync -> Bitwise.bor(acc, 0x1000)
          :create -> Bitwise.bor(acc, 0x0040)
          :truncate -> Bitwise.bor(acc, 0x0200)
          :exclusive -> Bitwise.bor(acc, 0x0080)
          _ -> acc
        end
      end)

    Bitwise.bor(base_flags, extra_flags)
  end
end
