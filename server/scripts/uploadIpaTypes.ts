export interface IpaBlobs {
  list(): Promise<string[]>
  upload(pathname: string): Promise<void>
  remove(pathnames: string[]): Promise<void>
}

export interface IpaPublication {
  pathname: string
  uploaded: boolean
  removed: string[]
}
