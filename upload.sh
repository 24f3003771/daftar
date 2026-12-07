#!/bin/sh
# usage: upload.sh <file> <content-type> <presigned-url>
curl -s -o /dev/null -w "%{http_code} $1\n" -X PUT -H "Content-Type: $2" --data-binary @"$1" "$3"
