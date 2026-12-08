# Gene-level counting from aligned paired-end reads (hg19), with gene annotation.
# Usage: Rscript scripts/02_count_features.R <alignment_dir>
suppressPackageStartupMessages({library(Rsubread); library(org.Hs.eg.db)})

align_dir <- commandArgs(trailingOnly = TRUE)[1]
files <- list.files(align_dir, pattern = "\\.(sam|bam)$", full.names = TRUE)
stopifnot(length(files) > 0)

fc <- featureCounts(files, annot.inbuilt = "hg19", isPairedEnd = TRUE, countReadPairs = TRUE)
ids <- as.character(fc$annotation$GeneID)
annotation <- data.frame(
  ENTREZID = ids,
  SYMBOL = mapIds(org.Hs.eg.db, ids, "SYMBOL", "ENTREZID"),
  GENENAME = mapIds(org.Hs.eg.db, ids, "GENENAME", "ENTREZID"))
write.table(cbind(annotation, fc$counts), "readcounts.tsv", sep = "\t", row.names = FALSE, quote = FALSE)
write.table(fc$stat, "assignment_summary.tsv", sep = "\t", row.names = FALSE, quote = FALSE)
