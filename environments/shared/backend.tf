terraform {
  backend "gcs" {
    bucket = "pos-mdc-tfstate"
    prefix = "terraform/shared/state"
  }
}
