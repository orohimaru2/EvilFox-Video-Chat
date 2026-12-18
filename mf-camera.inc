; Media Foundation source reader. All camera COM calls use the MTA.
MF_STREAM = 0FFFFFFFCh
macro mfcall obj, method, [arg] {
 common
    mov rcx,[obj]
    mov r11,[rcx]
    fastcall qword [r11+method*8],rcx,arg
}
macro mfdrop obj {

    cmp [obj],0
    je @f
    mfcall obj,2,0
    mov [obj],0
@@:
}
macro mfcheck {
    test eax,eax
    js .error
}
proc mf_init
    invoke CoInitializeEx,0,0
    test eax,eax
    js .done
    invoke MFStartup,20070h,0
    test eax,eax
    js .done
    mov [mf_started],1
.done:
    ret
endp

proc mf_clear uses rbx rsi
    mov rsi,[mf_list]
    test rsi,rsi
    jz .done
    xor ebx,ebx
.next:
    cmp ebx,[mf_count]
    jae .free
    mov rcx,[rsi+rbx*8]
    mov r11,[rcx]
    fastcall qword [r11+16],rcx
    inc ebx
    jmp .next
.free:
    invoke CoTaskMemFree,rsi
    mov [mf_list],0
.done:
    mov [mf_count],0
    ret
endp

proc mf_refresh
    call mf_clear
    cmp [mf_started],0
    je .done
    invoke MFCreateAttributes,mf_filter,1
    mfcheck
    mfcall mf_filter,24,mf_src_key,mf_cam_guid
    mfcheck
    invoke MFEnumDeviceSources,[mf_filter],mf_list,mf_count
    mfcheck
    jmp .done
.error:
    log_error mf_log,eax
.done:
    mfdrop mf_filter
    ret
endp

proc mf_name, slot
    cmp ecx,[mf_count]
    jae .none
    mov rax,[mf_list]
    mov rcx,[rax+rcx*8]
    mov r11,[rcx]
    fastcall qword [r11+12*8],rcx,mf_name_key,dev_caps,128,0
    test eax,eax
    js .none
    lea rax,[dev_caps]
    ret
.none:
    xor eax,eax
    ret
endp

proc mf_reap
    cmp [mf_worker],0
    je .done
    invoke WaitForSingleObject,[mf_worker],0
    test eax,eax
    jnz .done
    invoke CloseHandle,[mf_worker]
    mov [mf_worker],0
.done:
    ret
endp

proc mf_open uses rbx, slot
    mov ebx,ecx
    call mf_reap
    cmp [mf_worker],0
    jne .failed
    cmp ebx,[mf_count]
    jae .failed
    mov rax,[mf_list]
    mov rax,[rax+rbx*8]
    mov [mf_activate],rax
    mfcall mf_activate,1,0
    mov [mf_stop],0
    mov [mf_ready],0
    mov [mf_error],0
    mov [mf_result],0
    invoke CreateThread,0,0,mf_capture,0,0,0
    test rax,rax
    jz .release
    mov [mf_worker],rax
    mov [mf_active],1
    mov [video_camera],-1
    mov [video_empty_frames],0
    mov [video_next],0
    mov eax,1
    ret
.release:
    mfdrop mf_activate
.failed:
    xor eax,eax
    ret
endp

proc mf_close
    mov [mf_stop],1
    mov [mf_active],0
    mov [video_camera],0
    mov [video_ready],0
    invoke WaitForSingleObject,[mf_worker],350
    call mf_reap
    ret
endp

proc camera_grab uses rsi rdi
    cmp [mf_active],0
    jne .modern
    invoke SendMessageW,[video_camera],CAP_GRAB,0,0
    ret
.modern:
    cmp [mf_ready],0
    je .check
    lea rsi,[hd_pending]
    lea rdi,[hd_local]
    mov ecx,640*480*4/8
    rep movsq
    mov [mf_ready],0
    mov [video_ready],1
    ret
.check:
    mov eax,[mf_error]
    test eax,eax
    jz .done
    mov [mf_result],eax
    mov [video_empty_frames],100
    log_error mf_log,eax
.done:
    ret
endp

proc mf_capture uses rbx rsi rdi r12 r13 r14 r15, context
    invoke CoInitializeEx,0,0
    test eax,eax
    js .no_com
    mfcall mf_activate,33,mf_iid_source,mf_source
    mfcheck
    invoke MFCreateAttributes,mf_attrs,1
    mfcheck
    mfcall mf_attrs,21,mf_process,1
    mfcheck
    invoke MFCreateSourceReaderFromMediaSource,[mf_source],[mf_attrs],mf_reader
    mfcheck
    invoke MFCreateMediaType,mf_type
    mfcheck
    mfcall mf_type,24,mf_major,mf_video
    mfcheck
    mfcall mf_type,24,mf_subtype,mf_rgb32
    mfcheck
    mfcall mf_reader,7,MF_STREAM,0,[mf_type]
    mfcheck
    mfcall mf_reader,6,MF_STREAM,mf_current
    mfcheck
    mfcall mf_current,8,mf_size,mf_height
    mfcheck
    mov eax,[mf_width]
    dec eax
    cmp eax,8191
    ja .invalid
    mov eax,[mf_height]
    dec eax
    cmp eax,8191
    ja .invalid
    mfcall mf_current,7,mf_pitch,mf_stride
    test eax,eax
    jns .stride
    mov eax,[mf_width]
    shl eax,2
    neg eax
    mov [mf_stride],eax
.stride:
    mov eax,[mf_stride]
    cdq
    xor eax,edx
    sub eax,edx
    cmp eax,65536
    ja .invalid
    mov ecx,[mf_width]
    shl ecx,2
    cmp eax,ecx
    jb .invalid
    imul eax,[mf_height]
    mov r15d,eax
.next:
    cmp [mf_stop],0
    jne .cleanup
    mfcall mf_reader,9,MF_STREAM,0,0,mf_flags,0,mf_sample
    mfcheck
    test [mf_flags],23h
    jnz .invalid
    cmp [mf_sample],0
    je .next
    cmp [mf_ready],0
    jne .release
    mfcall mf_sample,41,mf_buffer
    mfcheck
    mfcall mf_buffer,3,mf_bytes,0,mf_length
    mfcheck
    cmp [mf_length],r15d
    jb .unlock
    call mf_convert
    mov [mf_ready],1
.unlock:
    mfcall mf_buffer,4
    mfdrop mf_buffer
.release:
    mfdrop mf_sample
    jmp .next
.invalid:
    mov eax,8007000Dh
.error:
    mov [mf_error],eax
.cleanup:
    mfdrop mf_buffer
    mfdrop mf_sample
    mfdrop mf_current
    mfdrop mf_type
    mfdrop mf_reader
    mfdrop mf_attrs
    mfdrop mf_source
    mfcall mf_activate,34,0
    mfdrop mf_activate
    invoke CoUninitialize
    xor eax,eax
    ret
.no_com:
    mov [mf_error],eax
    mfdrop mf_activate
    ret
endp

; Sample a centered 4:3 rectangle and retain full RGB for preview and JPEG.
proc mf_convert uses rbx rsi rdi r12 r13 r14 r15
    lea rdi,[hd_pending]
    mov r12,[mf_bytes]
    mov r14d,[mf_stride]
    test r14d,r14d
    jns @f
    neg r14d
@@:
    mov eax,[mf_width]
    imul eax,3
    mov ecx,[mf_height]
    shl ecx,2
    cmp eax,ecx
    jb .tall
    mov eax,ecx
    xor edx,edx
    mov ecx,3
    div ecx
    mov r15d,eax
    mov ecx,[mf_width]
    sub ecx,eax
    shr ecx,1
    lea r12,[r12+rcx*4]
    mov r13d,[mf_height]
    jmp .start
.tall:
    mov r15d,[mf_width]
    shr eax,2
    mov r13d,eax
    mov ecx,[mf_height]
    sub ecx,eax
    shr ecx,1
    imul ecx,r14d
    add r12,rcx
.start:
    mov eax,[mf_stride]
    shr eax,31
    xor eax,[camera_flip]
    jz @f
    mov eax,r13d
    dec eax
    imul eax,r14d
    add r12,rax
    neg r14d
@@:
    xor ebx,ebx
.row:
    mov eax,r13d
    imul eax,ebx
    xor edx,edx
    mov ecx,480
    div ecx
    imul eax,r14d
    cdqe
    lea rsi,[r12+rax]
    cmp r15d,640
    jne .resize
    mov ecx,640
    rep movsd
    jmp .next
.resize:
    xor r8d,r8d
    mov r9d,640
    mov ecx,640
.col:
    mov eax,r8d
    xor edx,edx
    div ecx
    mov eax,[rsi+rax*4]
    stosd
    add r8d,r15d
    dec r9d
    jnz .col
.next:
    inc ebx
    cmp ebx,480
    jb .row
    ret
endp

proc legacy_downsample uses rbx rsi rdi
    lea rsi,[hd_local]
    lea rdi,[video_local_pixels]
    mov ebx,96
.row:
    mov ecx,128
.col:
    mov eax,[rsi]
    mov edx,eax
    shr edx,3
    and edx,31
    mov r8d,eax
    shr r8d,6
    and r8d,3E0h
    or edx,r8d
    shr eax,9
    and eax,7C00h
    or eax,edx
    stosw
    add rsi,20
    loop .col
    add rsi,640*4*4
    dec ebx
    jnz .row
    ret
endp