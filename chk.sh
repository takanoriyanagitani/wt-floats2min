#!/bin/bash

wsm=./floats2min.wasm
wsm=./opt.wasm

input0() {
	printf ''
}

input1() {
	printf '0000 803f' |
		xxd -r -ps
}

input2() {
	(
		printf '0000 803f'
		printf '0000 003e'
	) |
		xxd -r -ps
}

input3() {
	(
		printf '0000 803f'
		printf '0000 0040'
		printf '0000 003e'
	) |
		xxd -r -ps
}

input4() {
	(
		printf '0000 803f'
		printf '0000 0040'
		printf '0000 003f'
		printf '0000 003e'
	) |
		xxd -r -ps
}

input5() {
	(
		printf '0000 803f'
		printf '0000 0040'
		printf '0000 003f'
		printf '0000 8040'
		printf '0000 003e'
	) |
		xxd -r -ps
}

input9() {
	(
		printf '0000 803f'
		printf '0000 0040'
		printf '0000 003f'
		printf '0000 8040'

		printf '0000 0040'
		printf '0000 0040'
		printf '0000 0040'
		printf '0000 0040'

		printf '0000 004e'
	) |
		xxd -r -ps
}

min4wazero() {
	\time -l wazero run "${wsm}"
}

input1GiB() {
	dd \
		if=/dev/zero \
		bs=1048576 \
		count=1024 \
		status=progress |
    cat \
      - \
      <(printf '0000 00be' | xxd -r -ps)
}

input16GiB() {
	dd \
		if=/dev/zero \
		bs=1048576 \
		count=16384 \
		status=progress |
    cat \
      - \
      <(printf '0000 00be' | xxd -r -ps)
}

min4human() {
	ifun='import functools;'
	iopr='import operator;'
	isys='import sys;'
	istr='import struct;'
	imports="${ifun} ${iopr} ${isys} ${istr}"

	python3 -c "${imports}"' functools.reduce(
    lambda state, f: f(state),
    [
      struct.Struct("<f").unpack,
      operator.itemgetter(0),
      print,
    ],
    sys.stdin.buffer.read(4),
  )'
}

check9() {
	input9 |
		min4wazero |
		min4human
}

input16GiB |
  min4wazero |
  min4human
