#!/bin/bash

rm -rf *.md

for file in *.html; do
    name=`echo $file | cut -d '.' -f 1`
    pandoc -f html -t gfm $file -o $name.md
done

sed -i 's/.html/.md/g' *.md