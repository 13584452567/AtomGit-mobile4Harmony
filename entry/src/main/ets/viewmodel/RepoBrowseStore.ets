import { ApiError } from '../common/ApiError';
import { OffsetPageRequest } from '../common/Pager';
import { RepoReadRepository } from '../repository/Ports';
import { LoadState } from './SessionStore';
import { CheckRun, RepoEntry, RepoFileContent, RepoSummary } from '../model/Entities';

export class FileBrowserLevel {
  readonly path: string;
  readonly name: string;
  readonly isDir: boolean;

  constructor(path: string, name: string, isDir: boolean) {
    this.path = path;
    this.name = name;
    this.isDir = isDir;
  }
}

const README_NAMES: string[] = [
  'readme', 'readme.md', 'readme.markdown', 'readme.mdown', 'readme.mkd', 'readme.rst'
];

@ObservedV2
export class RepoBrowseStore {
  @Trace state: LoadState = LoadState.Idle;
  @Trace repo: RepoSummary | undefined = undefined;
  @Trace entries: RepoEntry[] = [];
  @Trace file: RepoFileContent | undefined = undefined;
  @Trace readme: RepoFileContent | undefined = undefined;
  @Trace readmeLoading: boolean = false;
  @Trace checks: CheckRun[] = [];
  @Trace errorMessage: string = '';
  // 空串表示仓库根
  @Trace currentPath: string = '';
  @Trace browserLevels: FileBrowserLevel[] = [];

  private readonly dataSource: RepoReadRepository;
  private ciRequest: OffsetPageRequest | undefined = new OffsetPageRequest(1, 20);

  constructor(dataSource: RepoReadRepository) {
    this.dataSource = dataSource;
  }

  async open(owner: string, name: string): Promise<void> {
    this.state = LoadState.Loading;
    this.errorMessage = '';
    this.currentPath = '';
    this.file = undefined;
    this.readme = undefined;
    this.readmeLoading = false;
    this.repo = undefined;
    this.entries = [];
    this.checks = [];
    this.browserLevels = [];
    this.ciRequest = new OffsetPageRequest(1, 20);
    try {
      this.repo = await this.dataSource.repoDetail(owner, name);
      this.entries = await this.dataSource.listDir(this.repo.owner, this.repo.name, '');
      await this.loadReadme();
      await this.loadChecks();
      this.state = LoadState.Ready;
    } catch (err) {
      this.errorMessage = err instanceof ApiError ? err.toUserMessage() : '加载失败';
      this.state = LoadState.Error;
    }
  }

  async enterDir(path: string): Promise<void> {
    if (this.repo === undefined) {
      return;
    }
    this.state = LoadState.Loading;
    this.file = undefined;
    try {
      this.entries = await this.dataSource.listDir(this.repo.owner, this.repo.name, path);
      this.currentPath = path;
      this.errorMessage = '';
      this.state = LoadState.Ready;
    } catch (err) {
      this.errorMessage = err instanceof ApiError ? err.toUserMessage() : '打开目录失败';
      this.state = LoadState.Error;
    }
  }

  async goUp(): Promise<boolean> {
    if (this.currentPath.length === 0 || this.repo === undefined) {
      return false;
    }
    const idx = this.currentPath.lastIndexOf('/');
    const parent = idx <= 0 ? '' : this.currentPath.substring(0, idx);
    await this.enterDir(parent);
    return true;
  }

  async openFile(path: string): Promise<void> {
    if (this.repo === undefined) {
      return;
    }
    this.state = LoadState.Loading;
    try {
      this.file = await this.dataSource.fileContent(this.repo.owner, this.repo.name, path);
      this.errorMessage = '';
      this.state = LoadState.Ready;
    } catch (err) {
      this.errorMessage = err instanceof ApiError ? err.toUserMessage() : '打开文件失败';
      this.state = LoadState.Error;
    }
  }

  closeFile(): void {
    this.file = undefined;
  }

  async loadReadme(): Promise<void> {
    if (this.repo === undefined) {
      return;
    }
    this.readmeLoading = true;
    const entry: RepoEntry | undefined = this.findReadmeEntry();
    if (entry === undefined) {
      this.readme = undefined;
      this.readmeLoading = false;
      return;
    }
    try {
      const content: RepoFileContent = await this.dataSource.fileContent(
        this.repo.owner, this.repo.name, entry.path);
      this.readme = content.decodable ? content : undefined;
    } catch {
      this.readme = undefined;
    } finally {
      this.readmeLoading = false;
    }
  }

  private findReadmeEntry(): RepoEntry | undefined {
    for (const entry of this.entries) {
      if (entry.isDir()) {
        continue;
      }
      if (README_NAMES.indexOf(entry.name.toLowerCase()) >= 0) {
        return entry;
      }
    }
    return undefined;
  }

  async openEntry(entry: RepoEntry): Promise<void> {
    const next: FileBrowserLevel = new FileBrowserLevel(entry.path, entry.name, entry.isDir());
    this.browserLevels = this.browserLevels.concat([next]);
    if (entry.isDir()) {
      await this.enterDir(entry.path);
    } else {
      await this.openFile(entry.path);
    }
  }

  async backEntry(): Promise<void> {
    if (this.browserLevels.length === 0) {
      return;
    }
    const levels: FileBrowserLevel[] = this.browserLevels.slice(0, this.browserLevels.length - 1);
    this.browserLevels = levels;
    const top: FileBrowserLevel | undefined = levels.length > 0 ? levels[levels.length - 1] : undefined;
    if (top === undefined) {
      await this.enterDir('');
    } else if (top.isDir) {
      await this.enterDir(top.path);
    } else {
      await this.openFile(top.path);
    }
  }

  isBrowsing(): boolean {
    return this.browserLevels.length > 0;
  }

  browserTitle(): string {
    if (this.browserLevels.length === 0) {
      return this.rootLabel();
    }
    return this.browserLevels[this.browserLevels.length - 1].name;
  }

  hasMoreChecks(): boolean {
    return this.ciRequest !== undefined;
  }

  async loadChecks(): Promise<void> {
    if (this.repo === undefined || this.ciRequest === undefined) {
      return;
    }
    try {
      const request = this.ciRequest;
      const res = await this.dataSource.checkRuns(this.repo.owner, this.repo.name,
        this.repo.defaultBranch, request);
      this.checks = request.page === 1 ? res.items : this.checks.concat(res.items);
      this.ciRequest = res.nextRequest instanceof OffsetPageRequest ? res.nextRequest : undefined;
      this.errorMessage = '';
    } catch (err) {
      this.errorMessage = err instanceof ApiError ? err.toUserMessage() : '流水线状态不可用';
    }
  }

  rootLabel(): string {
    if (this.repo === undefined) {
      return '';
    }
    return this.currentPath.length === 0 ? this.repo.fullName : this.currentPath;
  }
}
