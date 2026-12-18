UPDATE_TIMER = 3
UPDATE_COMMAND_CAPACITY = 32000

proc update_launch uses rbx, manual
    mov [manual], rcx
    cmp [update_process], 0
    je .prepare
    invoke WaitForSingleObject, [update_process], 0
    test eax, eax
    jnz .done
    invoke CloseHandle, [update_process]
    mov [update_process], 0
.prepare:
    invoke GetSystemDirectoryW, update_powershell, 480
    test eax, eax
    jz .done
    cmp eax, 480
    jae .done
    lea rcx, [update_powershell+rax*2]
    invoke lstrcpyW, rcx, update_powershell_suffix
    invoke GetModuleFileNameW, 0, update_file, 32768
    test eax, eax
    jz .done
    cmp eax, 32768
    jae .done
    invoke MultiByteToWideChar, 65001, 8, update_script, update_script_end-update_script, update_utf16, 12000
    test eax, eax
    jz .done
    lea ebx, [rax*2]
    invoke lstrcpyW, update_command, update_command_prefix
    mov [update_chars], UPDATE_COMMAND_CAPACITY - update_prefix_length
    invoke CryptBinaryToStringW, update_utf16, ebx, 40000001h, update_command+2*update_prefix_length, update_chars
    test eax, eax
    jz .done
    invoke GetCurrentProcessId
    invoke wsprintfW, update_pid, update_pid_format, eax
    invoke SetEnvironmentVariableW, update_file_var, update_file
    invoke SetEnvironmentVariableW, update_pid_var, update_pid
    mov eax, [ui_language]
    lea rdx, [update_options+rax*4]
    invoke SetEnvironmentVariableW, update_language_var, rdx
    mov eax, dword [manual]
    lea rdx, [update_options+rax*4]
    invoke SetEnvironmentVariableW, update_manual_var, rdx
    invoke CreateProcessW, update_powershell, update_command, 0, 0, 0, 08000000h, 0, 0, update_startup, update_child
    test eax, eax
    jnz .process_started
    invoke GetLastError
    log_error log_update_launch, eax
    jmp .clear_environment
.process_started:
    mov rax, qword [update_child]
    mov [update_process], rax
    invoke CloseHandle, qword [update_child+8]
.clear_environment:
    invoke SetEnvironmentVariableW, update_file_var, 0
    invoke SetEnvironmentVariableW, update_pid_var, 0
    invoke SetEnvironmentVariableW, update_language_var, 0
    invoke SetEnvironmentVariableW, update_manual_var, 0
.done:
    ret
endp
