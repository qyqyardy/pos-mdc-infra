terraform {
  backend "gcs" {
    bucket = "pos-mdc-tfstate"         
    prefix = "terraform/staging/state" 
  }
}