(module

  (import "wasi_snapshot_preview1" "proc_exit" (func $proc_exit (param i32)))

  (import "wasi_snapshot_preview1" "fd_write"
    (func $fd_write (param i32 i32 i32 i32) (result i32)))

  (import "wasi_snapshot_preview1" "fd_read"
    (func $fd_read (param i32 i32 i32 i32) (result i32)))

  (global $STDIN i32 (i32.const 0))
  (global $STDOUT i32 (i32.const 1))
  (global $STDERR i32 (i32.const 2))

  (global $READ_BUF_SIZE i32 (i32.const 32768))

  (global $NAN32bits i32 (i32.const 0x7fc0_0000))

  (global $FD_READ_IOVEC_PTR i32 (i32.const 0x0001_0000))
  (global $FD_READ_IOBUF_PTR i32 (i32.const 0x0002_0000))
  (global $FD_READ_BREAD_PTR i32 (i32.const 0x0003_0000))

  (global $FD_WRIT_IOVEC_PTR i32 (i32.const 0x0004_0000))
  (global $FD_WRIT_IOBUF_PTR i32 (i32.const 0x0005_0000))
  (global $FD_WRIT_BWRIT_PTR i32 (i32.const 0x0006_0000))

  (memory (export "memory") 7)

  (func $fd2buf
    (param $fd i32)
    (param $iovec_ptr i32)
    (param $iobuf_ptr i32)
    (param $bread_ptr i32)

    (param $len i32)

    (result i32)

    ;; result:
    ;;   - 0 on EOF
    ;;   - <0 on error
    ;;   - >0 when some data read

    ;; setup the iovec
    local.get $iovec_ptr
    local.get $iobuf_ptr
    i32.store
    local.get $iovec_ptr
    local.get $len
    i32.store offset=4

    local.get $fd
    local.get $iovec_ptr
    i32.const 1 ;; single buffer
    local.get $bread_ptr
    call $fd_read
    i32.const 0
    i32.ne
    if
      i32.const 1
      call $proc_exit
      i32.const -1
      return
    end

    local.get $bread_ptr
    i32.load
  )

  (func $fd2buf_read_full_or_eof
    (param $fd i32)
    (param $iovec_ptr i32)
    (param $iobuf_ptr i32)
    (param $bread_ptr i32)

    (param $len i32)

    (result i32)

    (local $bytes_read_cur i32)
    (local $bytes_read_tot i32)

    (local $bytes2read i32)

    (local $ptr2 i32)

    i32.const 0
    local.tee $bytes_read_cur
    local.set $bytes_read_tot

    loop
      ;; compute the bytes to read
      local.get $len
      local.get $bytes_read_tot
      i32.sub
      local.tee $bytes2read
      i32.const 0
      i32.eq
      ;; fully read -> return len
      if
        local.get $len
        return
      end

      ;; compute the ptr
      local.get $iobuf_ptr
      local.get $bytes_read_tot
      i32.add
      local.set $ptr2

      ;; read
      local.get $fd
      local.get $iovec_ptr
      local.get $ptr2
      local.get $bread_ptr
      local.get $bytes2read
      call $fd2buf
      local.tee $bytes_read_cur
      i32.const 0
      i32.eq
      ;; return on EOF
      if
        local.get $bytes_read_tot
        return
      end

      ;; update the tot
      local.get $bytes_read_tot
      local.get $bytes_read_cur
      i32.add
      local.set $bytes_read_tot

      br 0
    end

    unreachable
  )

  (func $stdin2buf (result i32)
    ;; result:
    ;;   - 0: on no data
    ;;   - >0: number of i32
    ;;   - <0: error

    (local $ret i32)

    global.get $STDIN
    global.get $FD_READ_IOVEC_PTR
    global.get $FD_READ_IOBUF_PTR
    global.get $FD_READ_BREAD_PTR
    global.get $READ_BUF_SIZE
    call $fd2buf_read_full_or_eof
    local.tee $ret
    i32.const 0
    i32.eq
    if
      i32.const 0
      return
    end

    local.get $ret
    i32.const 0
    i32.lt_s
    if
      i32.const -1
      return
    end

    local.get $ret
    i32.const 2
    i32.shr_u
  )

  (func $min2stdout (param $min f32)
    ;; setup the iovec
    global.get $FD_WRIT_IOVEC_PTR
    global.get $FD_WRIT_IOBUF_PTR
    i32.store
    global.get $FD_WRIT_IOVEC_PTR
    i32.const 4 ;; 32-bit float = 4 bytes
    i32.store offset=4

    ;; copy the value
    global.get $FD_WRIT_IOBUF_PTR
    local.get $min
    f32.store

    global.get $STDOUT
    global.get $FD_WRIT_IOVEC_PTR
    i32.const 1 ;; single buffer
    global.get $FD_WRIT_BWRIT_PTR
    call $fd_write
    i32.const 0
    i32.ne
    if
      i32.const 1
      call $proc_exit
      return
    end
  )

  (func $buf2min (param $ptr i32) (param $cnt i32) (result f32)
    (local $eptr i32)
    (local $current i32)

    (local $min f32)

    ;; compute the end pointer
    local.get $ptr
    local.get $cnt
    i32.const 2
    i32.shl
    i32.add
    local.set $eptr

    local.get $ptr
    local.set $current

    ;; return NaN on no data
    local.get $cnt
    i32.eqz
    if
      global.get $NAN32bits
      f32.reinterpret_i32
      return
    end

    ;; init the min
    local.get $ptr
    f32.load
    local.set $min

    loop
      local.get $eptr
      local.get $current
      i32.le_u
      if
        local.get $min
        return
      end

      ;; compute the min
      ;;;; load the next value
      local.get $current
      f32.load
      ;;;; compute the min
      local.get $min
      f32.min
      local.set $min

      local.get $current
      i32.const 4
      i32.add
      local.set $current

      br 0
    end

    unreachable
  )

  (func $min_simd
    (param $vmin v128)
    (param $ptr i32)
    (param $cnt i32)
    (result v128)

    (local $min v128)
    (local $eptr i32)
    (local $current i32)

    ;; just return the vmin on no data
    local.get $cnt
    i32.eqz
    if
      local.get $vmin
      return
    end

    ;; init the min
    local.get $vmin
    local.set $min

    ;; compute the end pointer
    local.get $ptr
    local.get $cnt
    i32.const 4
    i32.shl
    i32.add
    local.set $eptr

    ;; init the ptr
    local.get $ptr
    local.set $current

    loop
      local.get $eptr
      local.get $current
      i32.le_u
      if
        local.get $min
        return
      end

      ;; load the vec
      local.get $current
      v128.load

      ;; compute the min
      local.get $min
      f32x4.min

      ;; update the min
      local.set $min

      local.get $current
      i32.const 16
      i32.add
      local.set $current

      br 0
    end

    unreachable
  )

  (func $min_scalar
    (param $pmin f32)
    (param $ptr i32)
    (param $cnt i32)
    (result f32)

    (local $eptr i32)
    (local $current i32)
    (local $min f32)

    ;; just return the pmin on no data
    local.get $cnt
    i32.eqz
    if
      local.get $pmin
      return
    end

    ;; init the min
    local.get $pmin
    local.set $min

    ;; compute the end pointer
    local.get $ptr
    local.get $cnt
    i32.const 2
    i32.shl
    i32.add
    local.set $eptr

    ;; init the ptr
    local.get $ptr
    local.set $current

    loop
      local.get $eptr
      local.get $current
      i32.le_u
      if
        local.get $min
        return
      end

      ;; load the value
      local.get $current
      f32.load
      ;; compute the min
      local.get $min
      f32.min
      ;; update the min
      local.set $min

      local.get $current
      i32.const 4
      i32.add
      local.set $current

      br 0
    end

    unreachable
  )

  (func $buf2min_simd
    (param $ptr i32)
    (param $cnt i32)
    (result f32)

    (local $min f32)

    (local $vcnt i32) ;; number of v128
    (local $scnt i32) ;; number of remaining f32

    (local $sptr i32) ;; pointer for the remaining f32

    (local $vmin v128)

    local.get $cnt
    i32.eqz
    ;; this func shouldn't be called when cnt <= 0
    if
      unreachable
    end

    ;; compute the vcnt
    local.get $cnt
    i32.const 2
    i32.shr_u
    local.tee $vcnt
    i32.eqz
    ;; just call the scalar version for too few floats
    if
      local.get $ptr
      local.get $cnt
      call $buf2min
      return
    end

    ;; init the 1st min vector
    local.get $ptr
    v128.load
    local.set $vmin

    ;; compute the scnt
    local.get $cnt
    local.get $vcnt
    i32.const 2
    i32.shl
    i32.sub
    local.set $scnt

    ;; compute the $sptr
    local.get $ptr
    local.get $vcnt
    i32.const 4
    i32.shl
    i32.add
    local.set $sptr

    ;; init the 1st min
    local.get $ptr
    f32.load
    local.set $min

    ;; simd part
    local.get $vmin
    local.get $ptr
    local.get $vcnt
    call $min_simd
    local.set $vmin

    ;; scalar part
    local.get $min
    local.get $sptr
    local.get $scnt
    call $min_scalar
    local.set $min

    ;; extract values from the vmin
    local.get $vmin
    f32x4.extract_lane 0
    local.get $vmin
    f32x4.extract_lane 1
    local.get $vmin
    f32x4.extract_lane 2
    local.get $vmin
    f32x4.extract_lane 3

    ;; get the min from the vec
    f32.min
    f32.min
    f32.min
    
    local.get $min
    f32.min
  )

  (func $stdin2min (result f32)
    (local $ret i32)
    (local $cnt i32)
    (local $tot i32)

    (local $current f32)
    (local $min f32)

    loop
      call $stdin2buf
      local.tee $cnt
      i32.eqz
      if
        local.get $tot
        i32.eqz
        ;; return NaN when tot = 0
        if
          global.get $NAN32bits
          f32.reinterpret_i32
          return
        end

        local.get $min
        return
      end

      ;; get the current min
      global.get $FD_READ_IOBUF_PTR
      local.get $cnt
      call $buf2min
      local.set $current

      local.get $tot
      i32.eqz
      ;; init the min
      if
        local.get $current
        local.set $min
      end

      ;; compute the global min
      local.get $min
      local.get $current
      f32.min
      local.set $min

      ;; update the tot
      local.get $tot
      local.get $cnt
      i32.add
      local.set $tot

      br 0
    end

    unreachable
  )

  (func $stdin2min_simd (result f32)
    (local $ret i32)
    (local $cnt i32)
    (local $tot i64)

    (local $current f32)
    (local $min f32)

    loop
      call $stdin2buf
      local.tee $cnt
      i32.eqz
      if
        local.get $tot
        i64.eqz
        ;; return NaN when tot = 0
        if
          global.get $NAN32bits
          f32.reinterpret_i32
          return
        end

        local.get $min
        return
      end

      ;; get the current min
      global.get $FD_READ_IOBUF_PTR
      local.get $cnt
      call $buf2min_simd
      local.set $current

      local.get $tot
      i64.eqz
      ;; init the min
      if
        local.get $current
        local.set $min
      end

      ;; compute the global min
      local.get $min
      local.get $current
      f32.min
      local.set $min

      ;; update the tot
      local.get $tot
      local.get $cnt
      i64.extend_i32_u
      i64.add
      local.set $tot

      br 0
    end

    unreachable
  )

  (func $main (export "_start")
    (local $ret i32)

    call $stdin2min_simd
    call $min2stdout
  )

)
