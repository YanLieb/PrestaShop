<!--*
 * For the full copyright and license information, please view the
 * docs/licenses/LICENSE.txt file that was distributed with this source code.
 *-->
<template>
  <div id="product-combinations-generate">
    <modal
      v-if="isModalShown"
      :modal-title="$t('modal.title')"
      :confirmation="true"
      :close-on-click-outside="false"
      @close="closeModal"
    >
      <template #body>
        <attributes-selector
          :attribute-groups="attributeGroups"
          :selected-attribute-groups="selectedAttributeGroups"
          @changeSelected="changeSelected"
          @removeSelected="removeSelected"
          @addSelected="addSelected"
          @toggleAll="toggleAll"
          v-if="attributeGroups"
        />

        <div
          v-if="newAttributeGroups.length"
          class="existing-combinations-attributes mt-3"
        >
          <p class="mb-2">
            {{ $t('generator.existing-combinations.help') }}
          </p>
          <div
            class="form-group"
            v-for="attributeGroup in newAttributeGroups"
            :key="attributeGroup.id"
          >
            <label :for="`existing_combinations_attribute_${attributeGroup.id}`">
              {{ attributeGroup.name }}
            </label>
            <select
              :id="`existing_combinations_attribute_${attributeGroup.id}`"
              class="form-control"
              :value="existingCombinationsAttributes[attributeGroup.id] ?? ''"
              @change="assignExistingCombinationsAttribute(attributeGroup, $event)"
            >
              <option value="">
                {{ $t('generator.existing-combinations.unchanged') }}
              </option>
              <option
                v-for="attribute in attributeGroup.attributes"
                :key="attribute.id"
                :value="attribute.id"
              >
                {{ attribute.name }}
              </option>
            </select>
          </div>
        </div>
      </template>

      <template #footer-confirmation>
        <div
          v-if="isMultiStoreActive"
          class="md-checkbox md-checkbox-inline w-100 mb-4"
        >
          <label>
            <input
              v-model="applyToAllShops"
              type="checkbox"
              id="generate_combinations_all_shop"
              name="generate_combinations_all_shop"
              class="form-check-input"
            >
            <i class="md-checkbox-control"/>
            {{ $t('label.apply-to-all-shops') }}
          </label>
        </div>

        <button
          type="button"
          class="btn btn-outline-secondary"
          @click.prevent.stop="closeModal"
          :aria-label="$t('modal.close')"
        >
          {{ $t('modal.close') }}
        </button>

        <button
          type="button"
          class="btn btn-primary"
          @click.prevent.stop="generateCombinations"
          :disabled="!generatedCombinationsNb || loading"
        >
          <span v-if="!loading">
            {{
              $tc('generator.action', generatedCombinationsNb, {
                'combinationsNb': generatedCombinationsNb,
              })
            }}
          </span>
          <span
            class="spinner-border spinner-border-sm"
            v-if="loading"
            role="status"
            aria-hidden="true"
          />
        </button>
      </template>
    </modal>
  </div>
</template>

<script lang="ts">
  import {generateCombinations} from '@pages/product/service/combination';
  import AttributesSelector from '@pages/product/combination/generator/AttributesSelector.vue';
  import isSelected from '@pages/product/combination/mixins/is-attribute-selected';
  import {getAllAttributeGroups, getProductAttributeGroups} from '@pages/product/service/attribute-group';
  import Modal from '@PSVue/components/Modal.vue';
  import {defineComponent} from 'vue';
  import ProductEventMap from '@pages/product/product-event-map';
  import {Attribute, AttributeGroup} from '@pages/product/combination/types';

  const {$} = window;

  const CombinationEvents = ProductEventMap.combinations;

  interface CombinationGeneratorStates {
    attributeGroups: Array<AttributeGroup>,
    selectedAttributeGroups: Record<string, AttributeGroup>,
    productAttributeGroups: Array<AttributeGroup>,
    existingCombinationsAttributes: Record<string, number>,
    autoSelectedAttributes: Array<{selectedAttribute: Attribute, attributeGroup: AttributeGroup}>,
    isModalShown: boolean,
    preLoading: boolean,
    loading: boolean,
    hasGeneratedCombinations: boolean,
    applyToAllShops: boolean,
  }

  export default defineComponent({
    name: 'CombinationGenerator',
    data(): CombinationGeneratorStates {
      return {
        attributeGroups: [],
        selectedAttributeGroups: {},
        productAttributeGroups: [],
        existingCombinationsAttributes: {},
        autoSelectedAttributes: [],
        isModalShown: false,
        preLoading: true,
        loading: false,
        hasGeneratedCombinations: false,
        applyToAllShops: false,
      };
    },
    props: {
      productId: {
        type: Number,
        required: true,
      },
      shopId: {
        type: Number,
        required: true,
      },
      isMultiStoreActive: {
        type: Boolean,
        required: true,
      },
      eventEmitter: {
        type: Object,
        required: true,
      },
    },
    mixins: [isSelected],
    components: {
      Modal,
      AttributesSelector,
    },
    computed: {
      generatedCombinationsNb(): number {
        const groupIds = Object.keys(this.selectedAttributeGroups);
        let combinationsNumber = 0;

        groupIds.forEach((attributeGroupId) => {
          const {attributes} = this.selectedAttributeGroups[attributeGroupId];

          if (!attributes.length) {
            return;
          }

          // Only start counting when at least one attribute is selected
          if (combinationsNumber === 0) {
            combinationsNumber = 1;
          }
          combinationsNumber *= this.selectedAttributeGroups[attributeGroupId].attributes.length;
        });

        return combinationsNumber;
      },
      /**
       * Selected groups the existing combinations do not use yet, they can be assigned one of the selected values
       */
      newAttributeGroups(): Array<AttributeGroup> {
        const productAttributeGroupIds = this.productAttributeGroups.map(
          (attributeGroup: AttributeGroup) => attributeGroup.id,
        );

        if (!productAttributeGroupIds.length) {
          return [];
        }

        return Object.values(this.selectedAttributeGroups).filter(
          (attributeGroup: AttributeGroup) => attributeGroup.attributes.length
            && !productAttributeGroupIds.includes(attributeGroup.id),
        );
      },
    },
    mounted() {
      this.initAttributeGroups();
      this.eventEmitter.on(CombinationEvents.openCombinationsGenerator, () => this.showModal());
    },
    methods: {
      /**
       * This methods is used to initialize combinations definitions
       */
      async initAttributeGroups(): Promise<void> {
        try {
          this.attributeGroups = await getAllAttributeGroups(this.shopId);
          window.prestaShopUiKit.init();
          this.preLoading = false;
          this.eventEmitter.emit(CombinationEvents.combinationGeneratorReady);
        } catch (error) {
          window.$.growl.error({message: error});
        }
      },
      /**
       * Show the modal, and execute PerfectScrollBar and Typehead
       */
      async showModal(): Promise<void> {
        if (this.preLoading) {
          return;
        }
        document.querySelector('body')?.classList.add('overflow-hidden');
        this.hasGeneratedCombinations = false;
        this.selectedAttributeGroups = {};
        this.existingCombinationsAttributes = {};
        this.autoSelectedAttributes = [];
        this.productAttributeGroups = [];
        this.isModalShown = true;
        await this.loadProductAttributeGroups();
      },
      async loadProductAttributeGroups(): Promise<void> {
        try {
          // Combination attributes are not shop-scoped, so the groups of every shop are fetched
          this.productAttributeGroups = await getProductAttributeGroups(this.productId, null);
        } catch (error) {
          window.$.growl.error({message: error});
        }
      },
      /**
       * Handle modal closing
       */
      closeModal(): void {
        this.isModalShown = false;
        document.querySelector('body')?.classList.remove('overflow-hidden');
        if (this.hasGeneratedCombinations) {
          this.eventEmitter.emit(CombinationEvents.refreshCombinationList);
        }
      },
      assignExistingCombinationsAttribute(attributeGroup: AttributeGroup, event: Event): void {
        const attributeId = Number((<HTMLSelectElement> event.target).value);

        if (!attributeId) {
          delete this.existingCombinationsAttributes[attributeGroup.id];

          if (!Object.keys(this.existingCombinationsAttributes).length) {
            this.unselectProductAttributes();
          }

          return;
        }

        this.existingCombinationsAttributes[attributeGroup.id] = attributeId;
        this.selectProductAttributes();
      },
      /**
       * Once the existing combinations get a new value, the values they already use must be part of the generation,
       * otherwise the other new values would create combinations without them.
       */
      selectProductAttributes(): void {
        this.productAttributeGroups.forEach((productAttributeGroup: AttributeGroup) => {
          // The selection compares attribute objects, so the ones of the selector must be used
          const attributeGroup = this.attributeGroups.find(
            (group: AttributeGroup) => group.id === productAttributeGroup.id,
          );

          if (!attributeGroup) {
            return;
          }

          productAttributeGroup.attributes.forEach((productAttribute: Attribute) => {
            const selectedAttribute = attributeGroup.attributes.find(
              (attribute: Attribute) => attribute.id === productAttribute.id,
            );

            if (
              selectedAttribute
              && !this.isSelected(selectedAttribute, attributeGroup, this.selectedAttributeGroups)
            ) {
              this.addSelected({selectedAttribute, attributeGroup});
              this.autoSelectedAttributes.push({selectedAttribute, attributeGroup});
            }
          });
        });
      },
      /**
       * Back to "unchanged": the values selected by selectProductAttributes are removed,
       * the ones picked by the user are kept
       */
      unselectProductAttributes(): void {
        this.autoSelectedAttributes.forEach(({selectedAttribute, attributeGroup}) => {
          this.removeSelected({selectedAttribute, selectedAttributeGroup: attributeGroup});
        });
        this.autoSelectedAttributes = [];
      },
      /**
       * Used when the user clicks on the Generate button of the modal
       */
      async generateCombinations(): Promise<void> {
        this.loading = true;
        const data: Record<string, any> = {attributes: {}, existing_combinations_attributes: {}};

        Object.keys(this.selectedAttributeGroups).forEach((attributeGroupId) => {
          data.attributes[attributeGroupId] = [];
          this.selectedAttributeGroups[attributeGroupId].attributes.forEach(
            (attribute: Attribute) => {
              data.attributes[attributeGroupId].push(attribute.id);
            },
          );
        });

        this.newAttributeGroups.forEach((attributeGroup: AttributeGroup) => {
          const attributeId = this.existingCombinationsAttributes[attributeGroup.id];

          // The value may have been unselected after being picked
          if (attributeGroup.attributes.some((attribute: Attribute) => attribute.id === attributeId)) {
            data.existing_combinations_attributes[attributeGroup.id] = attributeId;
          }
        });

        try {
          const response = await generateCombinations(
            this.productId,
            this.applyToAllShops ? null : this.shopId,
            data,
          );

          if (response.combination_ids.length || !response.updated_combination_ids.length) {
            $.growl({
              message: this.$t('generator.success', {
                combinationsNb: response.combination_ids.length,
              }),
            });
          }
          if (response.updated_combination_ids.length) {
            $.growl({
              message: this.$t('generator.existing-combinations.success', {
                combinationsNb: response.updated_combination_ids.length,
              }),
            });
          }
          this.selectedAttributeGroups = {};
          this.hasGeneratedCombinations = true;
          this.closeModal();
        } catch (error: any) {
          if (error.responseJSON && error.responseJSON?.error) {
            $.growl.error({message: error.responseJSON.error});
          } else {
            $.growl.error({message: error});
          }

          // Some existing combinations may have been extended before the error, they are not rolled back
          const updatedCombinationIds = error.responseJSON?.updated_combination_ids ?? [];

          if (updatedCombinationIds.length) {
            $.growl({
              message: this.$t('generator.existing-combinations.success', {
                combinationsNb: updatedCombinationIds.length,
              }),
            });
            this.hasGeneratedCombinations = true;
            this.eventEmitter.emit(CombinationEvents.refreshCombinationList);
            await this.loadProductAttributeGroups();
          }
        }

        this.loading = false;
      },
      /**
       * Remove the attribute if it's selected or add it
       *
       * @param {Object} selectedAttribute
       * @param {{id: int, name: string}} attributeGroup
       */
      changeSelected(
        {selectedAttribute, attributeGroup}: {
          selectedAttribute: Attribute,
          attributeGroup: AttributeGroup
        },
      ): void {
        if (
          !this.isSelected(
            selectedAttribute,
            attributeGroup,
            this.selectedAttributeGroups,
          )
        ) {
          this.addSelected({selectedAttribute, attributeGroup});
        } else {
          this.removeSelected({
            selectedAttribute,
            selectedAttributeGroup: attributeGroup,
          });
        }
      },
      /**
       * @param {Object} selectedAttribute
       * @param {{id: int, name: string}} attributeGroup
       */
      addSelected({selectedAttribute, attributeGroup}: {
        selectedAttribute: Attribute,
        attributeGroup: AttributeGroup
      }) {
        // Extra check to avoid adding same attribute twice which would cause a duplicate key error
        if (
          this.isSelected(
            selectedAttribute,
            attributeGroup,
            this.selectedAttributeGroups,
          )
        ) {
          return;
        }

        // Add copy of attribute group in selected groups
        if (!this.selectedAttributeGroups[attributeGroup.id]) {
          const newAttributeGroup = {
            [attributeGroup.id]: {
              id: attributeGroup.id,
              name: attributeGroup.name,
              attributes: [],
            },
          };

          // This is needed to correctly handle observation
          this.selectedAttributeGroups = {
            ...this.selectedAttributeGroups,
            ...newAttributeGroup,
          };
        }

        this.selectedAttributeGroups[attributeGroup.id].attributes.push(
          selectedAttribute,
        );
      },
      /**
       * @param {Object} selectedAttribute
       * @param {Object} selectedAttributeGroup
       */
      removeSelected({selectedAttribute, selectedAttributeGroup}: {
        selectedAttribute: Attribute,
        selectedAttributeGroup: AttributeGroup
      }) {
        if (
          !Object.prototype.hasOwnProperty.call(
            this.selectedAttributeGroups,
            selectedAttributeGroup.id,
          )
        ) {
          return;
        }

        const group = this.selectedAttributeGroups[selectedAttributeGroup.id];
        group.attributes = group.attributes.filter(
          (attribute: Record<string, any>) => attribute.id !== selectedAttribute.id,
        );
      },
      /**
       * Remove the attribute if it's selected or add it
       *
       * @param {Object} selectedAttribute
       * @param {{id: int, name: string}} attributeGroup
       */
      toggleAll({attributeGroup, select}: {attributeGroup: AttributeGroup, select: Record<string, any>}) {
        if (select) {
          attributeGroup.attributes.forEach((attribute: Attribute) => {
            this.addSelected({selectedAttribute: attribute, attributeGroup});
          });
        } else {
          attributeGroup.attributes.forEach((attribute: Attribute) => {
            this.removeSelected({
              selectedAttribute: attribute,
              selectedAttributeGroup: attributeGroup,
            });
          });
        }
      },
    },
  });
</script>
