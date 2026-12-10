<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

You power it up and it does something maybe connect a vga but dont just dont

## How to test

If you get a scanning electron microscope you can physically inspect the traces

## External hardware

This VGA driver requires an OpenAI API key, which is written into registers 0x67FFFFFF onwards. but be careful because the core program begins exactly 1 memory address after the API key ends (i dont know how to partition program memory)
