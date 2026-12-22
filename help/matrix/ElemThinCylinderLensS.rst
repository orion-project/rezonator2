.. index:: single: cylindrical lens (sagittal)
.. index:: single: lens (cylindrical, sagittal)

Sagittal Cylindrical Thin Lens
==============================

Python: ``elem_type='CylinderLensS'``

The sagittal cylindrical lens acts just like a general :doc:`thin lens <ElemThinLens>` but transforms a beam only in the :ref:`sagittal plane <working_planes>`. In the other plane, it has a unity matrix and does not affect the beam.

    .. image:: ElemThinCylinderLensS.png

.. seeAlso::

    - :doc:`../elem_matrs`
    - :doc:`../catalog`
    - :doc:`../elem_props`
