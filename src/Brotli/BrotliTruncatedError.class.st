"
The compressed data ends before the result is complete. What came so far has no mistake.

	[ Brotli decompress: ((Brotli compress: #[ 1 2 3 ]) allButLast: 1) ]
		on: BrotliTruncatedError
		do: [ :error | error description ]
"
Class {
	#name : 'BrotliTruncatedError',
	#superclass : 'BrotliError',
	#category : 'Brotli-Base',
	#package : 'Brotli',
	#tag : 'Base'
}
