; Camera frames use the same authenticated channel as audio.
VIDEO_DATA = 3
VIDEO_OFF = 4
VIDEO_WIDTH = 128
VIDEO_HEIGHT = 96
VIDEO_BYTES = VIDEO_WIDTH*VIDEO_HEIGHT*2
VIDEO_CHUNK = VOICE_BYTES-8
VIDEO_PARTS = (VIDEO_BYTES+VIDEO_CHUNK-1)/VIDEO_CHUNK
CAP_CONNECT = WM_USER+10
CAP_DISCONNECT = WM_USER+11
CAP_FRAME_CALLBACK = WM_USER+5
CAP_GET_FORMAT = WM_USER+44
CAP_SET_FORMAT = WM_USER+45
CAP_GRAB = WM_USER+61

proc video_open uses rbx, owner
    mov [owner], rcx
    mov [mf_result],0
    call mf_refresh
    fastcall device_find,2
    cmp eax,-2
    je .failed
    cmp eax,-1
    jne .selected
    cmp [mf_count],0
    je .legacy
    mov eax,10
.selected:
    cmp eax,10
    jb .legacy
    sub eax,10
    fastcall mf_open,eax
    ret
.legacy:
    invoke capCreateCaptureWindowW, window_title, WS_CHILD, 0, 0, 1, 1, [owner], 0
    test rax, rax
    jz .failed
    mov [video_camera], rax
    fastcall device_find, 2
    cmp eax, -2
    je .close
    cmp eax, -1
    je @f
    mov ebx, eax
    jmp .connect
@@:
    xor ebx, ebx
.connect:
    invoke SendMessageW, [video_camera], CAP_CONNECT, rbx, 0
    test eax, eax
    jnz .driver
    cmp word [dev_saved+512], 0
    jne .close
    inc ebx
    cmp ebx, 10
    jb .connect
    jmp .close
.driver:
    invoke SendMessageW, [video_camera], CAP_SET_FORMAT, 40, video_preferred
    invoke SendMessageW, [video_camera], CAP_GET_FORMAT, 0, 0
    cmp eax, 40
    jb .close
    cmp eax, 4096
    ja .close
    invoke SendMessageW, [video_camera], CAP_GET_FORMAT, eax, video_capture_format
    cmp eax, 40
    jb .close
    cmp dword [video_capture_format+16], 0
    jne .close
    movzx eax, word [video_capture_format+14]
    cmp eax, 24
    je .depth
    cmp eax, 32
    jne .close
.depth:
    shr eax, 3
    mov [video_pixel_bytes], eax
    mov ecx, dword [video_capture_format+4]
    cmp ecx, VIDEO_WIDTH
    jb .close
    cmp ecx, 4096
    ja .close
    imul eax, ecx
    add eax, 3
    and eax, -4
    mov [video_stride], eax
    mov eax, dword [video_capture_format+8]
    cdq
    xor eax, edx
    sub eax, edx
    cmp eax, VIDEO_HEIGHT
    jb .close
    cmp eax, 4096
    ja .close
    mov [video_source_height], eax
    invoke SendMessageW, [video_camera], CAP_FRAME_CALLBACK, 0, video_frame
    test eax, eax
    jz .close
    mov [video_next], 0
    mov [video_empty_frames], 0
    mov eax, 1
    ret
.close:
    call video_close
.failed:
    xor eax, eax
    ret
endp

proc video_close
    mov [video_present], 0
    cmp [mf_active],0
    je @f
    call mf_close
    ret
@@:
    cmp [video_camera], 0
    je .done
    invoke SendMessageW, [video_camera], CAP_FRAME_CALLBACK, 0, 0
    invoke SendMessageW, [video_camera], CAP_DISCONNECT, 0, 0
    invoke DestroyWindow, [video_camera]
    mov [video_camera], 0
.done:
    mov [video_ready], 0
    ret
endp

proc video_frame uses rsi rdi r12 r13 r14, camera, header
    cmp rcx, [video_camera]
    jne .done
    test rdx, rdx
    jz .done
    mov eax, [video_stride]
    imul eax, [video_source_height]
    cmp dword [rdx+12], eax
    jb .done
    cmp dword [rdx+8], eax
    jb .done
    mov r12, [rdx]
    test r12, r12
    jz .done
    lea rdi, [video_local_pixels]
    xor r13d, r13d
.row:
    mov eax, r13d
    imul eax, [video_source_height]
    xor edx, edx
    mov ecx, VIDEO_HEIGHT
    div ecx
    mov ecx,dword [video_capture_format+8]
    shr ecx,31
    xor ecx,[camera_flip]
    test ecx,ecx
    jz .top_down
    mov ecx, [video_source_height]
    dec ecx
    sub ecx, eax
    mov eax, ecx
.top_down:
    imul eax, [video_stride]
    lea rsi, [r12+rax]
    xor r14d, r14d
.column:
    mov eax, r14d
    imul eax, dword [video_capture_format+4]
    shr eax, 7
    imul eax, [video_pixel_bytes]
    movzx edx, byte [rsi+rax]
    shr edx, 3
    movzx ecx, byte [rsi+rax+1]
    shr ecx, 3
    shl ecx, 5
    or edx, ecx
    movzx ecx, byte [rsi+rax+2]
    shr ecx, 3
    shl ecx, 10
    or edx, ecx
    mov [rdi], dx
    add rdi, 2
    inc r14d
    cmp r14d, VIDEO_WIDTH
    jb .column
    inc r13d
    cmp r13d, VIDEO_HEIGHT
    jb .row
    mov [video_ready], 1
.done:
    mov eax, 1
    ret
endp

proc video_toggle, owner
    mov [owner], rcx
    cmp [voice_connected], 0
    je .done
    cmp [video_camera], 0
    je .open
    call video_close
    fastcall voice_send, video_off_packet, VOICE_CONTROL_BYTES
    mov [voice_state], voice_live_label
    cmp [video_remote_visible], 0
    je .render
    mov [voice_state], video_remote_label
    jmp .render
.open:
    fastcall video_open, [owner]
    test eax, eax
    jz .error
    mov [voice_state], video_live_label
    jmp .render
.error:
    log_error log_camera, 0
    mov [voice_state], video_error_label
.render:
    fastcall voice_render, [owner]
    invoke InvalidateRect, [owner], video_rect, 0
.done:
    ret
endp

proc video_poll uses rbx rsi rdi, owner
    mov [owner], rcx
    cmp [voice_connected], 0
    je .done
    invoke GetTickCount64
    cmp [video_remote_visible], 0
    je .capture
    cmp rax, [video_remote_until]
    jb .capture
    fastcall video_hide_remote, [owner]
    invoke GetTickCount64
.capture:
    cmp [screen_active], 0
    jne .due
    cmp [video_camera], 0
    je .done
.due:
    cmp rax, [video_next]
    jb .done
    add rax, 200
    mov [video_next], rax
    mov [video_ready], 0
    cmp [screen_active], 0
    je .camera_frame
    call screen_grab
    cmp [video_ready], 0
    jne .frame
    fastcall screen_toggle, [owner]
    mov [voice_state], screen_failure
    fastcall voice_render, [owner]
    ret
.camera_frame:
    call camera_grab
    cmp [video_ready], 0
    jne .frame
    inc [video_empty_frames]
    cmp [video_empty_frames], 30
    jb .done
    log_error log_camera_frames, 0
    call video_close
    fastcall voice_send, video_off_packet, VOICE_CONTROL_BYTES
    mov [voice_state], video_error_label
    fastcall voice_render, [owner]
    invoke InvalidateRect, [owner], video_rect, 0
    ret
.frame:
    mov [video_present], 1
    mov [video_empty_frames], 0
    inc [video_frame_id]
    mov eax, [video_frame_id]
    mov dword [video_tx+VOICE_CONTROL_BYTES], eax
    mov byte [video_tx+4],VIDEO_DATA
    mov word [video_tx+VOICE_CONTROL_BYTES+6],0
    mov [jpeg_parts],VIDEO_PARTS
    lea rsi,[video_local_pixels]
    cmp [mf_active],0
    je .start_packets
    cmp [screen_active],0
    jne .start_packets
    cmp [jpeg_peer],0
    je .old
    call jpeg_encode
    test eax,eax
    jz .old
    mov word [video_tx+VOICE_CONTROL_BYTES+6],ax
    mov byte [video_tx+4],8
    add eax,VIDEO_CHUNK-1
    xor edx,edx
    mov ecx,VIDEO_CHUNK
    div ecx
    mov [jpeg_parts],eax
    lea rsi,[jpeg_bytes]
    jmp .start_packets
.old:
    call legacy_downsample
.start_packets:
    xor ebx,ebx
.packet:
    mov word [video_tx+VOICE_CONTROL_BYTES+4], bx
    lea rdi, [video_tx+VOICE_CONTROL_BYTES+8]
    mov ecx, VIDEO_CHUNK/8
    rep movsq
    fastcall voice_send, video_tx, VOICE_AUDIO_BYTES
    inc ebx
    cmp ebx, [jpeg_parts]
    jb .packet
    invoke InvalidateRect, [owner], video_rect, 0
.done:
    ret
endp

proc video_receive uses rsi rdi, owner
    mov [owner], rcx
    mov eax, dword [voice_wire_rx+8]
    cmp eax, [video_remote_seq]
    jbe .done
    xor r8d,r8d
    mov r9d,VIDEO_PARTS
    cmp byte [voice_rx+4],8
    jne .count
    movzx r8d,word [voice_rx+VOICE_CONTROL_BYTES+6]
    test r8d,r8d
    jz .done
    cmp r8d,VIDEO_CHUNK*64
    ja .done
    lea eax,[r8+VIDEO_CHUNK-1]
    xor edx,edx
    mov ecx,VIDEO_CHUNK
    div ecx
    mov r9d,eax
.count:
    movzx ecx,word [voice_rx+VOICE_CONTROL_BYTES+4]
    cmp ecx,r9d
    jae .done
    mov eax, dword [voice_rx+VOICE_CONTROL_BYTES]
    cmp eax, [video_remote_id]
    jb .done
    je .part
    mov [video_remote_id], eax
    mov [jpeg_in],r8d
    mov [video_mask], 0
    mov [video_staging_seq], 0
.part:
    cmp [jpeg_in],r8d
    jne .done
    mov eax, dword [voice_wire_rx+8]
    cmp eax, [video_staging_seq]
    jbe .copy
    mov [video_staging_seq], eax
.copy:
    bts [video_mask], rcx
    jc .done
    imul ecx, VIDEO_CHUNK
    lea rdi, [video_staging+rcx]
    lea rsi, [voice_rx+VOICE_CONTROL_BYTES+8]
    mov ecx, VIDEO_CHUNK/8
    rep movsq
    mov rax,-1
    mov ecx,64
    sub ecx,r9d
    shr rax,cl
    cmp [video_mask], rax
    jne .done
    mov eax, [video_staging_seq]
    mov [video_remote_seq], eax
    cmp [jpeg_in],0
    je .raw
    call jpeg_decode
    test eax,eax
    jz .done
    mov [jpeg_show],1
    jmp .received
.raw:
    mov [jpeg_show],0
    lea rsi, [video_staging]
    lea rdi, [video_remote_pixels]
    mov ecx, VIDEO_BYTES/8
    rep movsq
.received:
    invoke GetTickCount64
    add rax, 2000
    mov [video_remote_until], rax
    mov [video_remote_visible], 1
    cmp [voice_state], voice_live_label
    jne .invalidate
    mov [voice_state], video_remote_label
    fastcall voice_render, [owner]
.invalidate:
    invoke InvalidateRect, [owner], video_rect, 0
.done:
    ret
endp

proc video_reset, owner
    mov [owner], rcx
    call video_close
    mov [video_present], 0
    mov [screen_active], 0
    mov [video_requested], 0
    mov [jpeg_peer],0
    mov [jpeg_show],0
    mov [video_remote_seq], 0
    mov [video_remote_id], 0
    mov [video_mask], 0
    mov [video_remote_visible], 0
    invoke InvalidateRect, [owner], video_rect, 0
    ret
endp

proc video_hide_remote, owner
    mov [owner], rcx
    mov [video_remote_visible], 0
    cmp [voice_state], video_remote_label
    jne .invalidate
    mov [voice_state], voice_live_label
    fastcall voice_render, [owner]
.invalidate:
    invoke InvalidateRect, [owner], video_rect, 0
    ret
endp