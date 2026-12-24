"
The result would be larger than the limit that the reader was given.

I am signalled at the beginning of the block that goes over the limit, before that block is read.

	[ Brotli decompress: (Brotli compress: (ByteArray new: 1000)) maximumSize: 999 ]
		on: BrotliLimitError
		do: [ :error | error description ]
"
Class {
	#name : 'BrotliLimitError',
	#superclass : 'BrotliError',
	#category : 'Brotli-Base',
	#package : 'Brotli',
	#tag : 'Base'
}
