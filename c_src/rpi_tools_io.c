#include <erl_nif.h>
#include <sys/ioctl.h>
#include <string.h>
#include <errno.h>
#include <unistd.h>
#include <stdint.h>
#include <fcntl.h>
#include <sys/stat.h>

// Maximum size for binary data in ioctl operations
#define MAX_IOCTL_DATA_SIZE 8192

// Helper function to convert errno to atom
static ERL_NIF_TERM make_errno_atom(ErlNifEnv* env, int err) {
    switch(err) {
        case EACCES: return enif_make_atom(env, "eacces");
        case EBADF: return enif_make_atom(env, "ebadf");
        case EFAULT: return enif_make_atom(env, "efault");
        case EINVAL: return enif_make_atom(env, "einval");
        case ENOTTY: return enif_make_atom(env, "enotty");
        case ENOMEM: return enif_make_atom(env, "enomem");
        case EPERM: return enif_make_atom(env, "eperm");
        case EIO: return enif_make_atom(env, "eio");
        case EBUSY: return enif_make_atom(env, "ebusy");
        case EAGAIN: return enif_make_atom(env, "eagain");
        case ENODEV: return enif_make_atom(env, "enodev");
        default: return enif_make_atom(env, "unknown_error");
    }
}

// Helper function to make error tuple
static ERL_NIF_TERM make_error(ErlNifEnv* env, int err) {
    return enif_make_tuple2(env,
        enif_make_atom(env, "error"),
        make_errno_atom(env, err));
}

// Helper function to make ok tuple
static ERL_NIF_TERM make_ok(ErlNifEnv* env, ERL_NIF_TERM value) {
    return enif_make_tuple2(env,
        enif_make_atom(env, "ok"),
        value);
}

/**
 * ioctl/3 NIF function
 * 
 * Arguments:
 *   fd - file descriptor (integer)
 *   request - ioctl request code (integer)
 *   arg - argument (integer or binary)
 * 
 * Returns:
 *   {:ok, result} - on success
 *   {:error, reason} - on failure
 */
static ERL_NIF_TERM ioctl_nif(ErlNifEnv* env, int argc, const ERL_NIF_TERM argv[]) {
    int fd;
    unsigned long request;
    ErlNifSInt64 arg_int;
    ErlNifBinary arg_bin;
    int result;
    int is_binary_arg = 0;
    
    // Get file descriptor
    if (!enif_get_int(env, argv[0], &fd)) {
        return enif_make_badarg(env);
    }
    
    // Get request code
    if (!enif_get_ulong(env, argv[1], &request)) {
        return enif_make_badarg(env);
    }
    
    // Check if arg is integer or binary
    if (enif_get_int64(env, argv[2], &arg_int)) {
        // Integer argument
        is_binary_arg = 0;
    } else if (enif_inspect_binary(env, argv[2], &arg_bin)) {
        // Binary argument
        is_binary_arg = 1;
        
        // Safety check on binary size
        if (arg_bin.size > MAX_IOCTL_DATA_SIZE) {
            return enif_make_tuple2(env,
                enif_make_atom(env, "error"),
                enif_make_atom(env, "data_too_large"));
        }
    } else {
        return enif_make_badarg(env);
    }
    
    // Perform ioctl based on argument type
    if (is_binary_arg) {
        // For binary data, we need to create a mutable buffer
        // since ioctl may modify the data
        unsigned char buffer[MAX_IOCTL_DATA_SIZE];
        memcpy(buffer, arg_bin.data, arg_bin.size);
        
        result = ioctl(fd, request, buffer);
        
        if (result == -1) {
            return make_error(env, errno);
        }
        
        // Return the modified buffer
        ERL_NIF_TERM result_binary;
        unsigned char* result_data = enif_make_new_binary(env, arg_bin.size, &result_binary);
        memcpy(result_data, buffer, arg_bin.size);
        
        return make_ok(env, result_binary);
    } else {
        // Integer argument - we need to handle both read and write cases
        // For read operations, ioctl modifies the value pointed to by arg
        // For write operations, the value is passed directly
        
        // We'll pass a pointer to a long that can be modified
        unsigned long arg_value = (unsigned long)arg_int;
        
        result = ioctl(fd, request, &arg_value);
        
        if (result == -1) {
            return make_error(env, errno);
        }
        
        // Return both the result code and the potentially modified argument value
        return make_ok(env, enif_make_ulong(env, arg_value));
    }
}

/**
 * Alternative ioctl implementation for simple integer arguments
 * that don't need to be modified (direct value passing)
 * 
 * ioctl_int/3
 * Arguments:
 *   fd - file descriptor (integer)
 *   request - ioctl request code (integer)
 *   arg - argument value (integer, passed directly)
 */
static ERL_NIF_TERM ioctl_int_nif(ErlNifEnv* env, int argc, const ERL_NIF_TERM argv[]) {
    int fd;
    unsigned long request;
    unsigned long arg;
    int result;
    
    if (!enif_get_int(env, argv[0], &fd)) {
        return enif_make_badarg(env);
    }
    
    if (!enif_get_ulong(env, argv[1], &request)) {
        return enif_make_badarg(env);
    }
    
    if (!enif_get_ulong(env, argv[2], &arg)) {
        return enif_make_badarg(env);
    }
    
    result = ioctl(fd, request, arg);
    
    if (result == -1) {
        return make_error(env, errno);
    }
    
    return make_ok(env, enif_make_int(env, result));
}

/**
 * ioctl with pointer to integer (for operations that modify an integer value)
 * 
 * ioctl_ptr/3
 * Arguments:
 *   fd - file descriptor (integer)
 *   request - ioctl request code (integer)
 *   arg - argument value (integer)
 * 
 * Returns the modified value
 */
static ERL_NIF_TERM ioctl_ptr_nif(ErlNifEnv* env, int argc, const ERL_NIF_TERM argv[]) {
    int fd;
    unsigned long request;
    int arg;
    int result;
    
    if (!enif_get_int(env, argv[0], &fd)) {
        return enif_make_badarg(env);
    }
    
    if (!enif_get_ulong(env, argv[1], &request)) {
        return enif_make_badarg(env);
    }
    
    if (!enif_get_int(env, argv[2], &arg)) {
        return enif_make_badarg(env);
    }
    
    result = ioctl(fd, request, &arg);
    
    if (result == -1) {
        return make_error(env, errno);
    }
    
    // Return the modified argument value
    return make_ok(env, enif_make_int(env, arg));
}

/**
 * open_fd/2 NIF function
 * Opens a file and returns the file descriptor
 * 
 * Arguments:
 *   path - file path (binary/string)
 *   flags - open flags (integer)
 * 
 * Returns:
 *   {:ok, fd} - on success
 *   {:error, reason} - on failure
 */
static ERL_NIF_TERM open_fd_nif(ErlNifEnv* env, int argc, const ERL_NIF_TERM argv[]) {
    ErlNifBinary path_bin;
    int flags;
    char path[4096];
    int fd;
    
    if (!enif_inspect_binary(env, argv[0], &path_bin)) {
        return enif_make_badarg(env);
    }
    
    if (!enif_get_int(env, argv[1], &flags)) {
        return enif_make_badarg(env);
    }
    
    // Ensure path is null-terminated
    if (path_bin.size >= sizeof(path)) {
        return enif_make_tuple2(env,
            enif_make_atom(env, "error"),
            enif_make_atom(env, "path_too_long"));
    }
    
    memcpy(path, path_bin.data, path_bin.size);
    path[path_bin.size] = '\0';
    
    // Open the file with mode 0666 (will be modified by umask)
    fd = open(path, flags, 0666);
    
    if (fd == -1) {
        return make_error(env, errno);
    }
    
    return make_ok(env, enif_make_int(env, fd));
}

/**
 * close_fd/1 NIF function
 * Closes a file descriptor
 * 
 * Arguments:
 *   fd - file descriptor (integer)
 * 
 * Returns:
 *   :ok - on success
 *   {:error, reason} - on failure
 */
static ERL_NIF_TERM close_fd_nif(ErlNifEnv* env, int argc, const ERL_NIF_TERM argv[]) {
    int fd;
    int result;
    
    if (!enif_get_int(env, argv[0], &fd)) {
        return enif_make_badarg(env);
    }
    
    result = close(fd);
    
    if (result == -1) {
        return make_error(env, errno);
    }
    
    return enif_make_atom(env, "ok");
}

// NIF function array
static ErlNifFunc nif_funcs[] = {
    {"ioctl", 3, ioctl_nif, 0},
    {"ioctl_int", 3, ioctl_int_nif, 0},
    {"ioctl_ptr", 3, ioctl_ptr_nif, 0},
    {"open_fd", 2, open_fd_nif, 0},
    {"close_fd", 1, close_fd_nif, 0}
};

// NIF module initialization
ERL_NIF_INIT(Elixir.RpiTools.IO, nif_funcs, NULL, NULL, NULL, NULL)