#/usr/bin/bash

echo "... GENERANDO ARCHIVO 'BAM'..."
echo " "
dorado basecaller fast pod5/ --kit-name SQK-NBD114-96 > basecalls.bam ;
echo "...GENERANDO 'FASTQ DEMULTIPLEX'..."
echo " "
dorado demux --no-classify --output-dir FASTQ/ --emit-fastq basecalls.bam ;
echo "...EL PROCESO DE DEMULTIPLEXADO CON DORADO HA FINALIZADO..."
echo " "
echo "...COMPRIMIENDO FASTQ..."
cd FASTQ/ ;
gzip *
echo "...LOS ARCHIVOS SE COMPRIMIERON CON EXITO..."
echo "...REVISA EL PESO DE LOS SIGUIENTES ARCHIVOS 'FASTQ.GZ'..."
echo "...ALGUNOS ARCHIVOS CONTIENEN RUIDO Y NO SE DEBEN CONSIDERAR..."
echo " " ;
ls -lSh ;
echo " " ;
echo "...done!"

