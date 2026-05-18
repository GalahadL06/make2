# Make2
Automated shell script to set up legacy android kernel compiling environment.

## Install
Download setup_make2.sh

Run
```
chmod +x setup_make2/sh
./setup_make2.sh
```

## Usage
To activate environment, run
```
compile2
```

Then replace any `make` with `make2`

For expample
```
make2 -j8
make2 mrproper
make2 O=out clean
```
