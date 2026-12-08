# Adapter trimming, then quality filtering, for paired-end Illumina FASTQ files.
# Usage: Rscript scripts/01_trim_and_filter.R <raw_dir> <out_dir>
suppressPackageStartupMessages({library(ShortRead); library(dada2)})

args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) stop("Usage: Rscript scripts/01_trim_and_filter.R <raw_dir> <out_dir>")
raw_dir <- args[1]
out_dir <- args[2]
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

# Illumina TruSeq adapters (read 1 and read 2 differ)
adapters <- c("1" = "AGATCGGAAGAGCACACGTCTGAACTCCAGTCA",
              "2" = "AGATCGGAAGAGCGTCGTGTAGGGAAAGAGTGT")

fastq <- function(dir, sample, read, suffix = "") file.path(dir, paste0(sample, "_", read, suffix, ".fastq"))

trim_adapter <- function(infile, outfile, adapter) {
  reads <- readFastq(infile)
  seqs <- sread(reads)
  # Partial adapter running off the 3' end of the read (10% mismatches allowed)
  keep <- end(trimLRPatterns(Rpattern = adapter, subject = seqs, max.Rmismatch = 0.1, ranges = TRUE))
  # Adapter starting anywhere inside the read: trimLRPatterns alone misses this
  # when other bases follow the adapter
  hits <- startIndex(vmatchPattern(substr(adapter, 1, 12), seqs, max.mismatch = 1))
  first <- vapply(hits, function(x) if (length(x)) min(x) else NA_integer_, integer(1))
  keep <- pmax(pmin(keep, first - 1L, na.rm = TRUE), 0L)
  # every record is kept so that pairs stay in the same order
  trimmed <- narrow(reads, start = 1, end = keep)
  if (file.exists(outfile)) file.remove(outfile)
  writeFastq(trimmed, outfile, compress = FALSE)
}

samples <- readLines("samples.txt")
stats <- list()
for (s in samples) {
  message("Processing ", s)
  for (r in c("1", "2")) {
    trim_adapter(fastq(raw_dir, s, r), fastq(out_dir, s, r, "_noadapter"), adapters[[r]])
  }
  # No fixed truncLen: it would discard every read shortened by adapter trimming
  stats[[s]] <- filterAndTrim(
    fwd = fastq(out_dir, s, "1", "_noadapter"), filt = fastq(out_dir, s, "1", "_clean"),
    rev = fastq(out_dir, s, "2", "_noadapter"), filt.rev = fastq(out_dir, s, "2", "_clean"),
    truncQ = 20, minLen = 20, maxN = 0, rm.phix = TRUE, compress = FALSE)
  file.remove(fastq(out_dir, s, c("1", "2"), "_noadapter"))
}

summary_table <- data.frame(sample = samples, do.call(rbind, stats), row.names = NULL)
summary_table$percent_kept <- round(100 * summary_table$reads.out / summary_table$reads.in, 1)
write.csv(summary_table, file.path(out_dir, "filtering_summary.csv"), row.names = FALSE)
print(summary_table)
