# VICNANOPORE
VICNANOPORE

# 0: generar los archivos basecalling.dorado.sh y commands.nanopore.sh
```r
1. copiar el contenido de cada CODE, dependiendo del caso (ej. commands.nanopore.sh)
2. en el terminal:
   cat > commands.nanopore.sh
3. ENTER
4. pegar el contenido
5. ENTER
6. cntrl + c
7. chmod 777 commands.nanopore.sh
```

# 1: CODE 1 : basecalling code (basecalling.dorado.sh)
```r

#!/usr/bin/env bash

# 0. creación del entorno "dorado" y programas a instalar en ese entorno
# conda create -n dorado
# conda activate dorado
# conda install bioconda::minimap2
# conda install hcc::dorado

source "$(conda info --base)/etc/profile.d/conda.sh"

MODEL=$1

echo "... (1/4) GENERANDO ARCHIVO 'BAM'..."
echo " "
dorado basecaller "$MODEL" pod5/ --kit-name SQK-NBD114-96 > basecalls.bam ;
echo "... (2/4) GENERANDO 'FASTQ DEMULTIPLEX'..."
echo " "
dorado demux --no-classify --output-dir FASTQ/ --emit-fastq basecalls.bam ;
echo "... (3/4) EL PROCESO DE DEMULTIPLEXADO CON DORADO HA FINALIZADO..."
echo " "
echo "... (4/4) COMPRIMIENDO FASTQ..."
cd FASTQ/ ;
gzip *
echo "...LOS ARCHIVOS SE COMPRIMIERON CON EXITO..."
echo "...REVISA EL PESO DE LOS SIGUIENTES ARCHIVOS 'FASTQ.GZ'..."
echo "...ALGUNOS ARCHIVOS CONTIENEN RUIDO Y NO SE DEBEN CONSIDERAR..."
echo " " ;
ls -lSh ;
echo " " ;
echo "...done!"

# USAGE: colocar el código en la carpeta donde tambien se encuentra "pod5/"
# bash basecalling.dorado.sh MODELO

# donde "MODELO" puede ser una de las tres siguientes opciones: 
# fast, emplear para el modo rápido "bash basecalling.dorado.sh fast"
# hac, emplear para el modo intermedio "bash basecalling.dorado.sh hac"
# sup, emplear para el modo más preciso "bash basecalling.dorado.sh sup"

```

# 2: CODE 2 : mapping code (commands.nanopore.sh)
```r

#!/usr/bin/env bash

# 0. programas a instalar en el entorno "vigen_nanopore"
# conda create -n vigen_nanopore ;
# conda activate vigen_nanopore ;
# conda config --set channel_priority flexible ;
# conda install bioconda::minimap2 ;
# conda install bioconda::samtools ;
# conda install bioconda::ivar ;
# conda install bioconda::mafft ;
# conda install bioconda::seqtk ;
## instalar el siguiente programa si fuera necesario por samtools
## conda install -c conda-forge ncurses

# 1. ubicar e inicializar conda
source "$(conda info --base)/etc/profile.d/conda.sh"

RED='\e[31m'
GREEN='\e[32m'
YELLOW='\e[33m'
CYAN='\e[36m'
BLUE='\e[0;34m'
PURPLE='\e[1;35m'
NC='\e[0m' # No Color

# 2. configurar variables
# 2.1. nucleos y referencia
THREADS=12
REF_FASTA=$1

# 2.2. parámetros de iVar
MIN_QUAL=10
MIN_FREQ=0.6
MIN_COV=5
echo " "
echo -e "${BLUE}-----------------------------"
echo "-- BIENVENIDO A VIGEN-PERU --"
echo "-----------------------------"
echo " "
echo " Estas son las caracteristicas configuradas para el ensamblaje:"
echo " "
echo " Núcleos empleados : ${THREADS}"
echo " Genoma de referencia : ${REF_FASTA}"
echo " Calidad mínima para la identificacion de bases : ${MIN_QUAL} (phred score)"
echo " Proporción para la identificación de bases : mayor o igual a ${MIN_FREQ}"
echo " Cobertura de secuenciación mínima para la identificación de bases : mayor o igual a ${MIN_COV}x"
echo -e " ${NC}"

# 2.3. crear carpetas de salida
mkdir -p 1.FASTQ/ 2.BAM/ 3.CONSENSUS/ 4.RESULTADOS/ ;

# 3. extraer nombres de muestra
for FASTQ in barcode*
do
SAMPLE=$(basename $FASTQ .gz)

# 4. mapeo con minimap2/samtools
echo -e "${PURPLE}#### TRABAJANDO EN LA MUESTRA '${SAMPLE}' ####${NC}"
echo -e " "
echo -e "${GREEN}...(1/7) Mapeando lecturas de la muestra '${SAMPLE}' contra la referencia...${NC}"

minimap2 -ax map-ont -t $THREADS $REF_FASTA $FASTQ | \
samtools view -u -F 4 - | \
samtools sort -@ $THREADS -o ${SAMPLE}.bam
samtools index ${SAMPLE}.bam

# 5. estimacion de cobertura
echo -e "${RED}...(2/7) Estimando cobertura y estadisticas del archivo '${SAMPLE}.bam'...${NC}"
samtools coverage ${SAMPLE}.bam > ${SAMPLE}_stats.txt

# 6. generación del Consenso con iVar
echo -e "${YELLOW}...(3/7) Generando consenso para la muestra '${SAMPLE}'...${NC}"
samtools mpileup -aa -A -d 0 -Q 0 --reference $REF_FASTA ${SAMPLE}.bam | \
ivar consensus -p ${SAMPLE}_consensus -q $MIN_QUAL -t $MIN_FREQ -m $MIN_COV -n N ;
echo -e " "
done

rm *_consensus.qual.txt ;
echo -e "${PURPLE}...¡El proceso de generación de consensos ha finalizado!...${NC}"

# 7. concatenar secuencias resultantes y modificar headers
echo -e "${CYAN}...(4/7) Concatenando secuencias...${NC}"
cat *.fa > secuencias_1.fasta ;
sed -e 's/Consensus_//g' secuencias_1.fasta | sed -e 's/_threshold.*//g' > secuencias_2.fasta ;

# 8. concatenar las estadisticas
echo -e "${CYAN}...(5/7) Concatenando estadisticas...${NC}"
for st1 in *_stats.txt
do
smp=$(basename $st1 _stats.txt)
st2=$(grep -v "start" $st1)
echo -e "$smp\t$st2"
done > statistics.txt 
sed "1i sample\trname\tstartpos\tendpos\tnumreads\tcovbases\ttotalcoverage_1x(%)\tmeandepth_x\tmeanbaseq\tmeanmapq" statistics.txt > statistics_0.txt ;
cut -f1,5,6,7,8  statistics_0.txt > statistics_1.txt ;
# cat statistics_1.txt ; 
rm statistics.txt statistics_0.txt *_stats.txt ;

# 9. alinear con referencia
echo -e "${GREEN}...(6/7) Alineando resultados...${NC}"
mafft --6merpair --thread $THREADS --quiet --addfragments secuencias_2.fasta $REF_FASTA > secuencias_3.fasta ;

# 10. estimar completeness de cada resultado
echo -e "${GREEN}...(7/7) Estimando métricas de los genomas ensamblados a '${MIN_COV}X'...${NC}"
echo " "

echo -e "${YELLOW}...Esta es la calidad de tu alineamiento (contenido del archivo 'general_statistics.tsv'):"
echo -e " "
INPUT="secuencias_3.fasta"
grep ">" $INPUT | sed 's/>//g' > input.txt
for line in $(cat input.txt)
do
echo $line > ${line}.seq
seqtk subseq $INPUT ${line}.seq > ${line}.fa
rm ${line}.seq
done
rm input.txt ;

for b1 in *.fa
do
genome1=$(basename $b1 .fa)
a1=$(grep -v ">" $b1 | grep -E -o "[actgACTG]" | wc -l )
a2=$(grep -v ">" $b1 | grep -E -o "[actgnryswkmbdhvACTGNRYSWKMBDHV-]" | wc -l )
a3=$(grep -v ">" $b1 | grep -E -o "[ryswkmbdhvRYSWKMBDHV]" | wc -l )
a4=$(echo "scale=4; ($a1 / $a2) * 100" | bc )
echo $genome1 $a1 $a2 $a3 $a4
done > temp.txt
sed "1i sample ACTG characters ambiguous coverage_${MIN_COV}x(%)" temp.txt | tr " " "\t" > actg_counts_${MIN_COV}x.tsv ; 
sed -i "s/_consensus//g" actg_counts_${MIN_COV}x.tsv ; 

# 11. mover los resultados a las carpetas
mv *.gz 1.FASTQ/ ;
mv *.bam *.bam.bai 2.BAM/ ;
mv *_consensus.fa 3.CONSENSUS/ ;
mv *.tsv statistics* secuencias* 4.RESULTADOS/ ;
rm temp.txt *.fa *.fai ; 
cd 4.RESULTADOS/ ;

# 12. generar estadisticas generales
join actg_counts_*.tsv statistics_1.txt > general_statistics.tsv ;
rm actg_counts_*.tsv statistics_1.txt ;
cat general_statistics.tsv | column -t ;
echo -e " ${NC}"
echo " "
echo "¡PROCESAMIENTO FINALIZADO TOTALMENTE!"
echo -e " "
echo -e "${BLUE}-----------------------------------------------------"
echo -e "-- REVISA LOS RESULTADOS EN LAS CARPETAS GENERADAS --"
echo -e "-----------------------------------------------------"
echo -e "-- '1.FASTQ' : contiene los archivos de lecturas originales en formato 'FASTQ.GZ'"
echo -e "-- '2.BAM' : contiene los archivos de mapeo de lecturas en formato 'BAM'"
echo -e "-- '3.CONSENSUS' : contiene las secuencias independientes generadas"
echo -e "-- '4. RESULTADOS': contiene"
echo -e "-------- 'general_statistics.tsv' ; con las métricas de ensamblaje de cada muestra"
echo -e "-------- 'secuencias_1, *_2, *_3 ; secuencias concatenadas con nombres crudos, con nombres editados,"
echo -e "--------  y el alineamiento general con el genoma de referencia en formato 'FASTA', respectivamente"
echo -e "${NC}"
echo -e ""
echo -e "BYE!"
echo -e ""

# USAGE: colocar el código en la carpeta donde se encuentran los archivos "FASTQ.GZ" y el "genoma_de_referencia.fasta"
# bash commands.nanopore.sh genoma_de_referencia.fasta
```
