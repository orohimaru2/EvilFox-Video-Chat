; Up to 64 authenticated chunks per frame. Only baseline 640x480 JPEG.
JPEG_MAX = VIDEO_CHUNK*64
proc jpeg_cleanup
    cmp [jpeg_graphics],0
    je @f
    invoke GdipDeleteGraphics,[jpeg_graphics]
    mov [jpeg_graphics],0
@@:
    cmp [jpeg_canvas],0
    je @f
    invoke GdipDisposeImage,[jpeg_canvas]
    mov [jpeg_canvas],0
@@:
    cmp [jpeg_bitmap],0
    je @f
    invoke GdipDisposeImage,[jpeg_bitmap]
    mov [jpeg_bitmap],0
@@:
    mfdrop jpeg_stream
    ret
endp

proc jpeg_encode uses rdi
    mov [jpeg_quality],75
.try:
    invoke SHCreateMemStream,0,0
    mov [jpeg_stream],rax
    test rax,rax
    jz .fail
    invoke GdipCreateBitmapFromScan0,640,480,2560,22009h,hd_local,jpeg_bitmap
    test eax,eax
    jnz .fail
    invoke GdipSaveImageToStream,[jpeg_bitmap],[jpeg_stream],jpeg_encoder,jpeg_params
    test eax,eax
    jnz .fail
    mfcall jpeg_stream,5,0,0,0
    test eax,eax
    js .fail
    mfcall jpeg_stream,3,jpeg_bytes,JPEG_MAX+1,jpeg_length
    test eax,eax
    js .fail
    call jpeg_cleanup
    mov eax,[jpeg_length]
    test eax,eax
    jz .fail
    cmp eax,JPEG_MAX
    jbe .ok
    sub [jpeg_quality],25
    jg .try
.fail:
    call jpeg_cleanup
    xor eax,eax
    ret
.ok:
    lea rdi,[jpeg_bytes+rax]
    mov ecx,JPEG_MAX
    sub ecx,eax
    xor eax,eax
    rep stosb
    mov eax,[jpeg_length]
    ret
endp

proc jpeg_decode uses rsi rdi
    mov eax,[jpeg_in]
    cmp eax,32
    jb .fail
    cmp eax,JPEG_MAX
    ja .fail
    cmp word [video_staging],0D8FFh
    jne .fail
    cmp word [video_staging+rax-2],0D9FFh
    jne .fail
    lea rdi,[video_staging+rax]
    lea rsi,[video_staging+2]
.marker:
    lea rax,[rsi+10]
    cmp rax,rdi
    ja .fail
    cmp byte [rsi],0FFh
    jne .fail
    mov al,[rsi+1]
    cmp al,0C0h
    je .dimensions
    cmp al,0DBh
    je .segment
    cmp al,0C4h
    je .segment
    cmp al,0E0h
    jne .fail
.segment:
    movzx eax,word [rsi+2]
    xchg al,ah
    cmp eax,2
    jb .fail
    lea rsi,[rsi+rax+2]
    jmp .marker
.dimensions:
    cmp byte [rsi+4],8
    jne .fail
    cmp dword [rsi+5],8002E001h
    jne .fail
    invoke SHCreateMemStream,video_staging,[jpeg_in]
    mov [jpeg_stream],rax
    test rax,rax
    jz .fail
    invoke GdipLoadImageFromStream,rax,jpeg_bitmap
    test eax,eax
    jnz .fail
    invoke GdipGetImageWidth,[jpeg_bitmap],jpeg_width
    test eax,eax
    jnz .fail
    cmp [jpeg_width],640
    jne .fail
    invoke GdipGetImageHeight,[jpeg_bitmap],jpeg_height
    test eax,eax
    jnz .fail
    cmp [jpeg_height],480
    jne .fail
    invoke GdipCreateBitmapFromScan0,640,480,2560,22009h,hd_remote,jpeg_canvas
    test eax,eax
    jnz .fail
    invoke GdipGetImageGraphicsContext,[jpeg_canvas],jpeg_graphics
    test eax,eax
    jnz .fail
    invoke GdipDrawImageRectI,[jpeg_graphics],[jpeg_bitmap],0,0,640,480
    test eax,eax
    jnz .fail
    call jpeg_cleanup
    mov eax,1
    ret
.fail:
    call jpeg_cleanup
    xor eax,eax
    ret
endp