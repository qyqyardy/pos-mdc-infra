# Sementara state bakal disimpen di lokal (file .tfstate bakal ke-generate di folder ini).
# Kalo lu udah bikin bucket GCS buat nyimpen state, uncomment blok di bawah ini:

/*
terraform {
  backend "gcs" {
    bucket = "nama-bucket-tfstate-lu" # Ganti pake nama bucket GCS lu nanti
    prefix = "terraform/staging/state"
  }
}
*/