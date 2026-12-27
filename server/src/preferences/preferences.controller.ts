import { Body, Controller, Get, Patch, UseGuards } from '@nestjs/common';
import { AuthGuard } from '../auth/auth.guard';
import { CurrentUser } from '../auth/decorators/current-user.decorator';
import { UpdatePreferencesDto } from './dto/update-preferences.dto';
import { PreferencesService } from './preferences.service';

@Controller('api/preferences')
@UseGuards(AuthGuard)
export class PreferencesController {
  constructor(private readonly preferencesService: PreferencesService) {}

  @Get()
  find(@CurrentUser('id') userId: string) {
    return this.preferencesService.find(userId);
  }

  @Patch()
  update(
    @CurrentUser('id') userId: string,
    @Body() changes: UpdatePreferencesDto,
  ) {
    return this.preferencesService.update(userId, changes);
  }
}
