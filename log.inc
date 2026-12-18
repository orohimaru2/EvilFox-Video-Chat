; The callers supply only fixed event names and numeric error codes.
LOG_LIMIT = 262144

proc log_init
    invoke GetEnvironmentVariableW, log_environment, log_path, 1000
    test eax, eax
    jz .done
    cmp eax, 1000
    jae .done
    lea rcx, [log_path+rax*2]
    invoke lstrcpyW, rcx, log_directory
    invoke CreateDirectoryW, log_path, 0
    invoke lstrlenW, log_path
    lea rcx, [log_path+rax*2]
    invoke lstrcpyW, rcx, log_filename
    mov [log_ready], 1
.done:
    ret
endp

proc log_open, owner
    mov [owner], rcx
    cmp [log_ready], 0
    je .missing
    invoke GetFileAttributesW, log_path
    cmp eax, -1
    je .missing
    invoke GetSystemDirectoryW, log_editor, 480
    test eax, eax
    jz .missing
    cmp eax, 480
    jae .missing
    lea rcx, [log_editor+rax*2]
    invoke lstrcpyW, rcx, log_notepad
    invoke wsprintfW, log_open_arg, log_open_format, log_path
    invoke ShellExecuteW, [owner], 0, log_editor, log_open_arg, 0, SW_SHOWNORMAL
    cmp rax, 32
    ja .done
.missing:
    mov eax, [ui_language]
    invoke MessageBoxW, [owner], qword [log_missing_label+rax*8], window_title, 40h
.done:
    ret
endp

proc log_write uses rbx, log_event, error_code
    locals
        timestamp SYSTEMTIME
        file_size dq ?
        written dd ?
        year dd ?
        month dd ?
        day dd ?
        hour dd ?
        minute dd ?
        second dd ?
    endl
    mov [log_event], rcx
    mov [error_code], rdx
    cmp [log_ready], 0
    je .done
    ; One writer at a time. Readers can keep the file open.
    invoke CreateFileW, log_path, 40000000h, 1, 0, 4, 80h, 0
    cmp rax, -1
    je .done
    mov rbx, rax
    lea rdx, [file_size]
    invoke GetFileSizeEx, rbx, rdx
    test eax, eax
    jz .close
    cmp [file_size], LOG_LIMIT
    jb .append
    invoke SetFilePointer, rbx, 0, 0, 0
    invoke SetEndOfFile, rbx
    test eax, eax
    jz .close
    jmp .format
.append:
    invoke SetFilePointer, rbx, 0, 0, 2
    cmp eax, -1
    je .close
.format:
    lea rcx, [timestamp]
    invoke GetSystemTime, rcx
    movzx eax, [timestamp.wYear]
    mov [year], eax
    movzx eax, [timestamp.wMonth]
    mov [month], eax
    movzx eax, [timestamp.wDay]
    mov [day], eax
    movzx eax, [timestamp.wHour]
    mov [hour], eax
    movzx eax, [timestamp.wMinute]
    mov [minute], eax
    movzx eax, [timestamp.wSecond]
    mov [second], eax
    invoke wsprintfA, log_line, log_format, [year], [month], [day], [hour], [minute], [second], [log_event], dword [error_code]
    cmp eax, 0
    jle .close
    lea r9, [written]
    invoke WriteFile, rbx, log_line, eax, r9, 0
.close:
    invoke CloseHandle, rbx
.done:
    ret
endp
